import AudioToolbox
import Foundation
import Testing
@testable import Submix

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

struct BoostAndEqualizerTests {
    @Test func boostRaisesQuietSamplesAndLimitsPeaks() {
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        defer { samples.deallocate() }
        samples.initialize(from: [0.1, 0.8], count: 2)
        var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: samples))
        let processor = RealtimeGainProcessor(sampleFormat: .float32, initialGain: 4)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: 2) }
        #expect(abs(samples[0] - 0.4) < 0.0001)
        #expect(samples[1] == 1)
    }
    @Test func equalizerSilenceStaysSilentAndFinite() {
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: 512)
        defer { samples.deallocate() }
        samples.initialize(repeating: 0, count: 512)
        var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: 2048, mData: samples))
        let processor = RealtimeGainProcessor(sampleFormat: .float32)
        processor.setEqualizer(Array(repeating: 12, count: 10), sampleRate: 48000)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: 256) }
        #expect((0..<512).allSatisfy { samples[$0] == 0 })
    }
}

struct EqualizerResponseTests {
    @Test func midBandCutAttenuatesTestTone() {
        let count = 4096
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: count)
        defer { samples.deallocate() }
        for i in 0..<count { samples.advanced(by: i).initialize(to: Float(0.2 * sin(2 * Double.pi * 1000 * Double(i) / 48000))) }
        var audio = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(count * 4), mData: samples))
        let processor = RealtimeGainProcessor(sampleFormat: .float32)
        var gains = Array(repeating: 0.0, count: 10); gains[5] = -12
        processor.setEqualizer(gains, sampleRate: 48000)
        withUnsafeMutablePointer(to: &audio) { processor.process($0, frameCount: UInt32(count)) }
        let energy = (1024..<count).reduce(0.0) { $0 + Double(samples[$1] * samples[$1]) } / Double(count - 1024)
        #expect(energy < 0.003)
        #expect((0..<count).allSatisfy { samples[$0].isFinite })
    }
}

struct SoundControlSeparationTests {
    @Test func volumeAndBoostRemainIndependent() {
        var controls = ApplicationAudioControls(boost: 3, gain: 0.5)
        #expect(controls.effectiveGain == 1.5)
        controls.gain = 0.25
        #expect(controls.boost == 3)
        #expect(controls.effectiveGain == 0.75)
    }
    @Test func bypassPreservesCurve() {
        var controls = ApplicationAudioControls()
        controls.equalizer[5] = -6
        controls.equalizerEnabled = false
        #expect(controls.effectiveEqualizer == Array(repeating: 0, count: 10))
        #expect(controls.equalizer[5] == -6)
        controls.equalizerEnabled = true
        #expect(controls.effectiveEqualizer[5] == -6)
    }
    @Test @MainActor func legacyGainMigratesWithoutChangingLevel() throws {
        let entry = ApplicationAudioPreferences.Entry(gain: 2.5, isMuted: false, preferredDeviceUID: nil)
        #expect(entry.controls.boost == 3)
        #expect(abs(entry.controls.effectiveGain - 2.5) < 0.00001)
        let saved = ApplicationAudioPreferences.Entry(boost: 4, equalizerEnabled: false, equalizer: Array(repeating: 2, count: 10), gain: 0.25, isMuted: false, preferredDeviceUID: nil)
        let restored = try JSONDecoder().decode(ApplicationAudioPreferences.Entry.self, from: JSONEncoder().encode(saved))
        #expect(restored.controls.boost == 4)
        #expect(restored.controls.gain == 0.25)
        #expect(!restored.controls.equalizerEnabled)
        #expect(restored.controls.equalizer == Array(repeating: 2, count: 10))
    }
}
