import AudioToolbox
import Foundation
import Synchronization

final class RealtimeGainProcessor: @unchecked Sendable {
    enum SampleFormat: Sendable {
        case float32
        case float64
    }

    private let equalizer = RealtimeEqualizer()
    func setEqualizer(_ bands: [Double], sampleRate: Double) { equalizer.configure(bands, sampleRate: sampleRate) }
    private let measuredPeak = Atomic<Double>(0)
    private let clippedSampleCount = Atomic<UInt64>(0)
    var peak: Double { measuredPeak.load(ordering: .relaxed) }
    var clippedSamples: UInt64 { clippedSampleCount.load(ordering: .relaxed) }
    private let targetGain = Atomic<Double>(1)
    private let sampleFormat: SampleFormat
    private let rampFrameCount: UInt32
    private var currentGain: Double = 1

    init(sampleFormat: SampleFormat, rampFrameCount: UInt32 = 256, initialGain: Double = 1) {
        let initial = initialGain.isFinite ? min(max(initialGain, 0), 4) : 1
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
        targetGain.store(muted ? 0 : gain.isFinite ? min(max(gain, 0), 4) : 1, ordering: .relaxed)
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
            var channelOffset = 0
            for buffer in buffers {
                defer { channelOffset += max(1, Int(buffer.mNumberChannels)) }
                guard let data = buffer.mData else { continue }
                let channels = max(1, Int(buffer.mNumberChannels))
                let sampleIndex = Int(frame) * channels
                switch sampleFormat {
                case .float32:
                    let samples = data.assumingMemoryBound(to: Float.self)
                    for channel in 0..<channels {
                        let processed = equalizer.sample(Double(samples[sampleIndex + channel]), channel: channelOffset + channel, gain: gain)
                        samples[sampleIndex + channel] = Float(processed)
                        let magnitude = abs(Double(samples[sampleIndex + channel]))
                        peak = max(peak, magnitude)
                        if magnitude > 1 { clipped &+= 1 }
                    }
                case .float64:
                    let samples = data.assumingMemoryBound(to: Double.self)
                    for channel in 0..<channels {
                        samples[sampleIndex + channel] = equalizer.sample(samples[sampleIndex + channel], channel: channelOffset + channel, gain: gain)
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

/// Fixed storage allocated before rendering; coefficients published as atomic scalars.
private final class RealtimeEqualizer: @unchecked Sendable {
    private let coefficients: UnsafeMutablePointer<Atomic<Double>>
    private let state: UnsafeMutablePointer<Double>
    private let enabled = Atomic<Bool>(false)
    init() {
        coefficients = .allocate(capacity: 50)
        for i in 0..<50 { coefficients.advanced(by: i).initialize(to: Atomic(i % 5 == 0 ? 1 : 0)) }
        state = .allocate(capacity: 2560)
        state.initialize(repeating: 0, count: 2560)
    }
    deinit { coefficients.deinitialize(count: 50); coefficients.deallocate(); state.deinitialize(count: 2560); state.deallocate() }
    func configure(_ gains: [Double], sampleRate: Double) {
        guard gains.count == 10, sampleRate > 0 else { return }
        let frequencies: [Double] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
        for i in 0..<10 {
            let gain = gains[i].isFinite ? min(12, max(-12, gains[i])) : 0
            let a = pow(10, gain / 40)
            let w = 2 * Double.pi * min(frequencies[i], sampleRate * 0.45) / sampleRate
            let alpha = sin(w) / 2.8
            let denominator = 1 + alpha / a
            let values = [(1 + alpha * a) / denominator, -2 * cos(w) / denominator, (1 - alpha * a) / denominator, -2 * cos(w) / denominator, (1 - alpha / a) / denominator]
            for j in 0..<5 { coefficients[i * 5 + j].store(values[j], ordering: .relaxed) }
        }
        enabled.store(gains.contains { abs($0) > 0.001 }, ordering: .relaxed)
    }
    func sample(_ input: Double, channel: Int, gain: Double) -> Double {
        var value = input
        if enabled.load(ordering: .relaxed), channel < 128 {
            for band in 0..<10 {
                let c = band * 5, s = channel * 20 + band * 2
                let output = coefficients[c].load(ordering: .relaxed) * value + state[s]
                state[s] = coefficients[c + 1].load(ordering: .relaxed) * value - coefficients[c + 3].load(ordering: .relaxed) * output + state[s + 1]
                state[s + 1] = coefficients[c + 2].load(ordering: .relaxed) * value - coefficients[c + 4].load(ordering: .relaxed) * output
                value = output
            }
        }
        value *= gain
        // Peak limiting is enabled for boost or EQ; unity bypass remains bit-compatible.
        if gain > 1 || enabled.load(ordering: .relaxed) { value = min(1, max(-1, value)) }
        return value.isFinite ? value : 0
    }
}
