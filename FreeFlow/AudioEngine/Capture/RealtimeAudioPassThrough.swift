import AudioToolbox
import Darwin
import Synchronization

final class RealtimeAudioCounters: Sendable {
    private let callbackCount = Atomic<UInt64>(0)
    private let frameCount = Atomic<UInt64>(0)

    func reset() {
        callbackCount.store(0, ordering: .relaxed)
        frameCount.store(0, ordering: .relaxed)
    }

    func record(frames: UInt64) {
        callbackCount.wrappingAdd(1, ordering: .relaxed)
        frameCount.wrappingAdd(frames, ordering: .relaxed)
    }

    func snapshot() -> (callbackCount: UInt64, frameCount: UInt64) {
        (
            callbackCount.load(ordering: .relaxed),
            frameCount.load(ordering: .relaxed)
        )
    }
}

enum RealtimeAudioPassThrough {
    static func copy(
        input: UnsafePointer<AudioBufferList>,
        output: UnsafeMutablePointer<AudioBufferList>,
        bytesPerFrame: UInt32,
        counters: RealtimeAudioCounters
    ) {
        let inputBuffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outputBuffers = UnsafeMutableAudioBufferListPointer(output)
        let bufferCount = min(inputBuffers.count, outputBuffers.count)
        // An aggregate that contains a duplex physical device places that device's
        // input streams before the process tap. The tap streams are the suffix.
        let inputOffset = inputBuffers.count - bufferCount
        var copiedFrames: UInt64 = 0

        for index in 0..<bufferCount {
            let inputIndex = inputOffset + index
            guard let source = inputBuffers[inputIndex].mData,
                  let destination = outputBuffers[index].mData
            else { continue }
            let byteCount = min(inputBuffers[inputIndex].mDataByteSize, outputBuffers[index].mDataByteSize)
            memcpy(destination, source, Int(byteCount))
            if bytesPerFrame > 0 {
                copiedFrames = max(copiedFrames, UInt64(byteCount / bytesPerFrame))
            }
        }

        counters.record(frames: copiedFrames)
    }
}
