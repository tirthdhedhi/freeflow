import AudioToolbox
import Testing
@testable import FreeFlow

struct RealtimeGainProcessorTests {

    @Test func outputGainKeepsDeviceChannelsIndependentAndBounded() {
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: 4)
        defer { samples.deallocate() }
        samples.initialize(repeating: 1, count: 4)
        var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 4, mDataByteSize: 16, mData: samples))
        let processor = RealtimeOutputGain(initialGains: [1, 1, 0.25, 0.25])!
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frames: 999, bits: 32) }
        #expect(Array(UnsafeBufferPointer(start: samples, count: 4)) == [1, 1, 0.25, 0.25])
        #expect(RealtimeOutputGain(initialGains: Array(repeating: 1, count: 129)) == nil)
    }

    @Test func meterReportsPeakAndClipping() {
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        defer { samples.deallocate() }
        samples.initialize(from: [0.5, 1.5], count: 2)
        var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: samples))
        let processor = RealtimeGainProcessor(sampleFormat: .float32)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: 2) }
        #expect(processor.peak == 1.5)
        #expect(processor.clippedSamples == 1)
    }

    @Test(arguments: [0.0, 0.25]) func restoredGainAppliesFromFirstSample(initial: Double) {
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: 4)
        defer { samples.deallocate() }
        samples.initialize(repeating: 1, count: 4)
        var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
            mNumberChannels: 1, mDataByteSize: 16, mData: UnsafeMutableRawPointer(samples)
        ))
        let processor = RealtimeGainProcessor(sampleFormat: .float32, initialGain: initial)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: 4) }
        #expect(Array(UnsafeBufferPointer(start: samples, count: 4)) == Array(repeating: Float(initial), count: 4))
    }

    @Test func rampsToTargetWithoutAOneSampleDiscontinuity() {
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: 8)
        defer { samples.deallocate() }
        samples.initialize(repeating: 1, count: 8)
        var audio = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(
                mNumberChannels: 1,
                mDataByteSize: UInt32(8 * MemoryLayout<Float>.size),
                mData: UnsafeMutableRawPointer(samples)
            )
        )
        let processor = RealtimeGainProcessor(sampleFormat: .float32, rampFrameCount: 4)
        processor.setGain(0, muted: false)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: 8) }
        #expect(Array(UnsafeBufferPointer(start: samples, count: 8)) == [0.75, 0.5, 0.25, 0, 0, 0, 0, 0])
    }

    @Test func muteRampsDoublePrecisionAudioToSilence() {
        let samples = UnsafeMutablePointer<Double>.allocate(capacity: 2)
        defer { samples.deallocate() }
        samples.initialize(repeating: 1, count: 2)
        var audio = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(
                mNumberChannels: 1,
                mDataByteSize: UInt32(2 * MemoryLayout<Double>.size),
                mData: UnsafeMutableRawPointer(samples)
            )
        )
        let processor = RealtimeGainProcessor(sampleFormat: .float64, rampFrameCount: 2)
        processor.setGain(4, muted: true)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: 2) }
        #expect(samples[0] == 0.5)
        #expect(samples[1] == 0)
    }
}
