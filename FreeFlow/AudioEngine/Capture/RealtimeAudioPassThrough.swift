import AudioToolbox
import Darwin
import Synchronization

final class RealtimeAudioCounters: Sendable {
    private let overloadCount = Atomic<UInt64>(0)
    var overloads: UInt64 { overloadCount.load(ordering: .relaxed) }
    func recordOverload() { overloadCount.wrappingAdd(1, ordering: .relaxed) }
    private let callbackCount = Atomic<UInt64>(0)
    private let frameCount = Atomic<UInt64>(0)

    func reset() {
        overloadCount.store(0, ordering: .relaxed)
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
        bytesPerSample: UInt32,
        counters: RealtimeAudioCounters,
        sourceChannelCount: Int? = nil,
        outputChannelMap: [Int]? = nil
    ) {
        let inputBuffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outputBuffers = UnsafeMutableAudioBufferListPointer(output)
        guard bytesPerSample > 0, !inputBuffers.isEmpty, !outputBuffers.isEmpty else {
            counters.record(frames: 0)
            return
        }

        let outputChannels = outputBuffers.reduce(0) { $0 + Int($1.mNumberChannels) }
        let requiredChannels = sourceChannelCount ?? outputChannels
        guard requiredChannels > 0 else { return }
        var inputOffset = inputBuffers.count
        var selectedChannels = 0
        while inputOffset > 0, selectedChannels < requiredChannels {
            inputOffset -= 1
            selectedChannels += Int(inputBuffers[inputOffset].mNumberChannels)
        }

        var frameCount = Int.max
        for index in inputOffset..<inputBuffers.count {
            let buffer = inputBuffers[index]
            let stride = Int(bytesPerSample) * max(1, Int(buffer.mNumberChannels))
            frameCount = min(frameCount, Int(buffer.mDataByteSize) / stride)
        }
        for buffer in outputBuffers {
            let stride = Int(bytesPerSample) * max(1, Int(buffer.mNumberChannels))
            frameCount = min(frameCount, Int(buffer.mDataByteSize) / stride)
        }
        guard frameCount != Int.max, frameCount > 0 else {
            counters.record(frames: 0)
            return
        }

        for frame in 0..<frameCount {
            var channel = 0
            for outputBuffer in outputBuffers {
                guard let destination = outputBuffer.mData else { continue }
                let destinationChannels = Int(outputBuffer.mNumberChannels)
                for destinationChannel in 0..<destinationChannels {
                    if let source = samplePointer(
                        buffers: inputBuffers,
                        offset: inputOffset,
                        frame: frame,
                        channel: outputChannelMap.flatMap { channel < $0.count ? $0[channel] : nil } ?? (sourceChannelCount == nil ? channel : channel % requiredChannels),
                        bytesPerSample: Int(bytesPerSample)
                    ) {
                        let destinationOffset = (frame * destinationChannels + destinationChannel) * Int(bytesPerSample)
                        memcpy(destination.advanced(by: destinationOffset), source, Int(bytesPerSample))
                    }
                    channel += 1
                }
            }
        }

        counters.record(frames: UInt64(frameCount))
    }

    private static func samplePointer(
        buffers: UnsafeMutableAudioBufferListPointer,
        offset: Int,
        frame: Int,
        channel: Int,
        bytesPerSample: Int
    ) -> UnsafeMutableRawPointer? {
        var remainingChannel = channel
        for index in offset..<buffers.count {
            let buffer = buffers[index]
            let channels = Int(buffer.mNumberChannels)
            if remainingChannel < channels, let data = buffer.mData {
                return data.advanced(by: (frame * channels + remainingChannel) * bytesPerSample)
            }
            remainingChannel -= channels
        }
        return nil
    }
}
