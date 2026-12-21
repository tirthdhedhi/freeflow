import AudioToolbox
import Synchronization

final class RealtimeGainProcessor: @unchecked Sendable {
    enum SampleFormat: Sendable {
        case float32
        case float64
    }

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

        for frame in 0..<frameCount {
            let gain = frame < rampFrames ? currentGain + step * Double(frame + 1) : target
            for buffer in buffers {
                guard let data = buffer.mData else { continue }
                let channels = max(1, Int(buffer.mNumberChannels))
                let sampleIndex = Int(frame) * channels
                switch sampleFormat {
                case .float32:
                    let samples = data.assumingMemoryBound(to: Float.self)
                    for channel in 0..<channels { samples[sampleIndex + channel] *= Float(gain) }
                case .float64:
                    let samples = data.assumingMemoryBound(to: Double.self)
                    for channel in 0..<channels { samples[sampleIndex + channel] *= gain }
                }
            }
        }
        currentGain = target
    }
}
