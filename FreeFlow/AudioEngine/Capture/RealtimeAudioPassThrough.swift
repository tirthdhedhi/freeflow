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
        var copiedFrames: UInt64 = 0

        for index in 0..<bufferCount {
            guard let source = inputBuffers[index].mData,
                  let destination = outputBuffers[index].mData
            else { continue }
            let byteCount = min(inputBuffers[index].mDataByteSize, outputBuffers[index].mDataByteSize)
            memcpy(destination, source, Int(byteCount))
            if bytesPerFrame > 0 {
                copiedFrames = max(copiedFrames, UInt64(byteCount / bytesPerFrame))
            }
        }

        counters.record(frames: copiedFrames)
    }
}
