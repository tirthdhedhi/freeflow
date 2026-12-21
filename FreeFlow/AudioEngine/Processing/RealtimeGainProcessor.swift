import AudioToolbox
import Synchronization

final class RealtimeGainProcessor: @unchecked Sendable {
    enum SampleFormat: Sendable {
        case float32
        case float64
    }

    private let measuredPeak = Atomic<Double>(0)
    private let clippedSampleCount = Atomic<UInt64>(0)
    var peak: Double { measuredPeak.load(ordering: .relaxed) }
    var clippedSamples: UInt64 { clippedSampleCount.load(ordering: .relaxed) }
    private let targetGain = Atomic<Double>(1)
    private let sampleFormat: SampleFormat
    private let rampFrameCount: UInt32
    private var currentGain: Double = 1

    init(sampleFormat: SampleFormat, rampFrameCount: UInt32 = 256, initialGain: Double = 1) {
        let initial = initialGain.isFinite ? min(max(initialGain, 0), 1) : 1
        currentGain = initial
        targetGain.store(initial, ordering: .relaxed)
        self.sampleFormat = sampleFormat
        self.rampFrameCount = max(1, rampFrameCount)
    }

    convenience init?(format: AudioStreamBasicDescription, rampFrameCount: UInt32 = 256, initialGain: Double = 1) {
        guard format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        else { return nil }
        switch format.mBitsPerChannel {
        case 32: self.init(sampleFormat: .float32, rampFrameCount: rampFrameCount, initialGain: initialGain)
        case 64: self.init(sampleFormat: .float64, rampFrameCount: rampFrameCount, initialGain: initialGain)
        default: return nil
        }
    }

    func setGain(_ gain: Double, muted: Bool) {
        targetGain.store(muted ? 0 : min(max(gain, 0), 1), ordering: .relaxed)
    }

    func process(_ audio: UnsafeMutablePointer<AudioBufferList>, frameCount: UInt32) {
        guard frameCount > 0 else { return }
        let target = targetGain.load(ordering: .relaxed)
        let rampFrames = min(frameCount, rampFrameCount)
        let step = (target - currentGain) / Double(rampFrames)
        let buffers = UnsafeMutableAudioBufferListPointer(audio)

        var peak: Double = 0
        var clipped: UInt64 = 0
        for frame in 0..<frameCount {
            let gain = frame < rampFrames ? currentGain + step * Double(frame + 1) : target
            for buffer in buffers {
                guard let data = buffer.mData else { continue }
                let channels = max(1, Int(buffer.mNumberChannels))
                let sampleIndex = Int(frame) * channels
                switch sampleFormat {
                case .float32:
                    let samples = data.assumingMemoryBound(to: Float.self)
                    for channel in 0..<channels {
                        samples[sampleIndex + channel] *= Float(gain)
                        let magnitude = abs(Double(samples[sampleIndex + channel]))
                        peak = max(peak, magnitude)
                        if magnitude > 1 { clipped &+= 1 }
                    }
                case .float64:
                    let samples = data.assumingMemoryBound(to: Double.self)
                    for channel in 0..<channels {
                        samples[sampleIndex + channel] *= gain
                        let magnitude = abs(samples[sampleIndex + channel])
                        peak = max(peak, magnitude)
                        if magnitude > 1 { clipped &+= 1 }
                    }
                }
            }
        }
        measuredPeak.store(peak, ordering: .relaxed)
        clippedSampleCount.wrappingAdd(clipped, ordering: .relaxed)
        currentGain = target
    }
}

/// Targets are written by the main actor; current gains belong exclusively to the render callback.
/// Storage is allocated before I/O and released only after AudioDeviceStop/DestroyIOProc.
final class RealtimeOutputGain: @unchecked Sendable {
    private let targets: UnsafeMutablePointer<Atomic<Double>>
    private let current: UnsafeMutablePointer<Double>
    let channelCount: Int

    init?(initialGains: [Double]) {
        guard !initialGains.isEmpty, initialGains.count <= 128 else { return nil }
        channelCount = initialGains.count
        targets = .allocate(capacity: channelCount)
        current = .allocate(capacity: channelCount)
        for index in initialGains.indices {
            let value = initialGains[index].isFinite ? min(max(initialGains[index], 0), 1) : 1
            targets.advanced(by: index).initialize(to: Atomic(value))
            current.advanced(by: index).initialize(to: value)
        }
    }

    deinit {
        targets.deinitialize(count: channelCount)
        targets.deallocate()
        current.deinitialize(count: channelCount)
        current.deallocate()
    }

    func setGain(_ gain: Double, channels: Range<Int>) {
        guard gain.isFinite else { return }
        for index in channels where index >= 0 && index < channelCount {
            targets[index].store(min(max(gain, 0), 1), ordering: .relaxed)
        }
    }

    func process(_ audio: UnsafeMutablePointer<AudioBufferList>, frames: UInt32, bits: UInt32) {
        let buffers = UnsafeMutableAudioBufferListPointer(audio)
        var channelBase = 0
        for buffer in buffers {
            let channels = Int(buffer.mNumberChannels)
            guard let data = buffer.mData, channels > 0 else { channelBase += channels; continue }
            let available = min(Int(frames), Int(buffer.mDataByteSize) / max(1, channels * Int(bits / 8)))
            for channel in 0..<channels where channelBase + channel < channelCount {
                let index = channelBase + channel
                let target = targets[index].load(ordering: .relaxed)
                let ramp = min(available, 256)
                let start = current[index]
                for frame in 0..<available {
                    let gain = frame < ramp ? start + (target - start) * Double(frame + 1) / Double(max(1, ramp)) : target
                    if bits == 32 { data.assumingMemoryBound(to: Float.self)[frame * channels + channel] *= Float(gain) }
                    else if bits == 64 { data.assumingMemoryBound(to: Double.self)[frame * channels + channel] *= gain }
                }
                current[index] = target
            }
            channelBase += channels
        }
    }
}
