import AudioToolbox
import Testing
@testable import FreeFlow

struct RealtimeAudioPassThroughTests {
    @Test func copiesAudioAndCountsCallbacksWithoutAllocation() {
        let source = UnsafeMutablePointer<Float>.allocate(capacity: 4)
        let destination = UnsafeMutablePointer<Float>.allocate(capacity: 4)
        defer {
            source.deallocate()
            destination.deallocate()
        }
        source.initialize(from: [0.25, -0.5, 0.75, -1], count: 4)
        destination.initialize(repeating: 0, count: 4)

        var input = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(
                mNumberChannels: 2,
                mDataByteSize: UInt32(4 * MemoryLayout<Float>.size),
                mData: UnsafeMutableRawPointer(source)
            )
        )
        var output = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(
                mNumberChannels: 2,
                mDataByteSize: UInt32(4 * MemoryLayout<Float>.size),
                mData: UnsafeMutableRawPointer(destination)
            )
        )
        let counters = RealtimeAudioCounters()

        withUnsafePointer(to: &input) { inputPointer in
            withUnsafeMutablePointer(to: &output) { outputPointer in
                RealtimeAudioPassThrough.copy(
                    input: inputPointer,
                    output: outputPointer,
                    bytesPerFrame: UInt32(2 * MemoryLayout<Float>.size),
                    counters: counters
                )
            }
        }

        #expect(Array(UnsafeBufferPointer(start: destination, count: 4)) == [0.25, -0.5, 0.75, -1])
        let snapshot = counters.snapshot()
        #expect(snapshot.callbackCount == 1)
        #expect(snapshot.frameCount == 2)
    }

    @Test func failureDescriptionsGiveActionablePermissionGuidance() {
        #expect(AudioCaptureFailure.invalidSelection.description.contains("unavailable"))
        #expect(AudioCaptureFailure.permissionDenied.description.contains("Privacy & Security"))
    }
}
