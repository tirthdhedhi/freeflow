import AudioToolbox
import CoreAudio
import Foundation
import Testing
@testable import FreeFlow

struct RealtimeAudioPassThroughTests {
    @Test func coalescedDefaultReadMatchesDirectCoreAudioRead() throws {
        let direct: AudioObjectID = try CoreAudioPropertyReader.value(
            objectID: AudioObjectID(kAudioObjectSystemObject), as: AudioObjectID.self,
            selector: kAudioHardwarePropertyDefaultOutputDevice
        )
        let coalesced: AudioObjectID = (try? CoreAudioPropertyReader.value(
            objectID: AudioObjectID(kAudioObjectSystemObject), as: AudioObjectID.self,
            selector: kAudioHardwarePropertyDefaultOutputDevice
        )) ?? kAudioObjectUnknown
        #expect(coalesced == direct)
    }


    @Test func routingDraftStagesAndNormalizesSelection() {
        let original = AudioRoutePreference.device(uid: "airpods")
        var draft = AudioRoutingDraft(preference: original)
        draft.selectedUIDs.insert("speakers")
        #expect(original == .device(uid: "airpods"))
        #expect(draft.preference == .devices(uids: ["airpods", "speakers"]))
        draft.selectedUIDs.remove("airpods")
        #expect(draft.preference == .device(uid: "speakers"))
        draft.selectedUIDs.removeAll()
        #expect(draft.preference == nil)
    }

    @Test func overloadDiagnosticsResetWithSessionCounters() {
        let counters = RealtimeAudioCounters()
        counters.recordOverload()
        counters.recordOverload()
        #expect(counters.overloads == 2)
        counters.reset()
        #expect(counters.overloads == 0)
    }

    @Test func multipleRoutesDeduplicateFallbackAndRestore() {
        let a = outputDevice(id: "a", isDefault: true)
        let b = outputDevice(id: "b", isDefault: false)
        let preference = AudioRoutePreference.devices(uids: ["b", "a", "b"])
        #expect(AudioRouteResolver.outputDevices(for: preference, in: [a, b]).map(\.id) == ["b", "a"])
        #expect(AudioRouteResolver.outputDevices(for: .devices(uids: ["b"]), in: [a]).map(\.id) == ["a"])
        #expect(AudioRouteResolver.outputDevices(for: .devices(uids: ["b"]), in: [a, b]).map(\.id) == ["b"])
    }

    @Test func automationRejectsAmbiguousOrUnknownCommands() {
        #expect(AudioAutomationCommand(url: URL(string: "freeflow://volume?app=test.player&value=0.4")!)?.applicationIdentity == "bundle:test.player")
        #expect(AudioAutomationCommand(url: URL(string: "freeflow://mute?app=a&app=b&value=true")!) == nil)
        #expect(AudioAutomationCommand(url: URL(string: "https://volume?app=a&value=1")!) == nil)
        #expect(AudioAutomationCommand(url: URL(string: "freeflow://unknown?value=1")!) == nil)
    }

    @Test func stereoFanOutRepeatsIntoIndependentOutputBuffers() {
        let source = UnsafeMutablePointer<Float>.allocate(capacity: 4)
        let destination = UnsafeMutablePointer<Float>.allocate(capacity: 8)
        defer { source.deallocate(); destination.deallocate() }
        source.initialize(from: [0.2, 0.4, 0.6, 0.8], count: 4)
        destination.initialize(repeating: 0, count: 8)
        var input = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: 16, mData: source))
        var output = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 4, mDataByteSize: 32, mData: destination))
        let counters = RealtimeAudioCounters()
        withUnsafePointer(to: &input) { inputPointer in
            withUnsafeMutablePointer(to: &output) {
                RealtimeAudioPassThrough.copy(input: inputPointer, output: $0, bytesPerSample: 4, counters: counters, sourceChannelCount: 2)
            }
        }
        #expect(Array(UnsafeBufferPointer(start: destination, count: 8)) == [0.2, 0.4, 0.2, 0.4, 0.6, 0.8, 0.6, 0.8])
        #expect(counters.snapshot().frameCount == 2)
    }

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
                    bytesPerSample: UInt32(MemoryLayout<Float>.size),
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

    @Test func selectsTapSuffixAfterPhysicalDeviceInput() {
        let microphone = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        let tap = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        let destination = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        defer {
            microphone.deallocate()
            tap.deallocate()
            destination.deallocate()
        }
        microphone.initialize(repeating: 0, count: 2)
        tap.initialize(from: [0.4, -0.4], count: 2)
        destination.initialize(repeating: 0, count: 2)

        let inputSize = MemoryLayout<AudioBufferList>.size + MemoryLayout<AudioBuffer>.size
        let inputRaw = UnsafeMutableRawPointer.allocate(byteCount: inputSize, alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { inputRaw.deallocate() }
        let input = inputRaw.bindMemory(to: AudioBufferList.self, capacity: 1)
        input.pointee.mNumberBuffers = 2
        let inputBuffers = UnsafeMutableAudioBufferListPointer(input)
        inputBuffers[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: microphone)
        inputBuffers[1] = AudioBuffer(mNumberChannels: 2, mDataByteSize: 8, mData: tap)

        var output = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: 8, mData: destination)
        )
        let counters = RealtimeAudioCounters()
        withUnsafeMutablePointer(to: &output) {
            RealtimeAudioPassThrough.copy(input: UnsafePointer(input), output: $0, bytesPerSample: 4, counters: counters)
        }
        #expect(destination[0] == 0.4)
        #expect(destination[1] == -0.4)
    }

    @Test func deinterleavesStereoTapForSeparateHardwareBuffers() {
        let tap = UnsafeMutablePointer<Float>.allocate(capacity: 4)
        let left = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        let right = UnsafeMutablePointer<Float>.allocate(capacity: 2)
        defer { tap.deallocate(); left.deallocate(); right.deallocate() }
        tap.initialize(from: [0.1, -0.1, 0.2, -0.2], count: 4)
        left.initialize(repeating: 0, count: 2)
        right.initialize(repeating: 0, count: 2)
        var input = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 2, mDataByteSize: 16, mData: tap))
        let outputSize = MemoryLayout<AudioBufferList>.size + MemoryLayout<AudioBuffer>.size
        let raw = UnsafeMutableRawPointer.allocate(byteCount: outputSize, alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        let output = raw.bindMemory(to: AudioBufferList.self, capacity: 1)
        output.pointee.mNumberBuffers = 2
        let buffers = UnsafeMutableAudioBufferListPointer(output)
        buffers[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: left)
        buffers[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 8, mData: right)
        withUnsafePointer(to: &input) {
            RealtimeAudioPassThrough.copy(input: $0, output: output, bytesPerSample: 4, counters: RealtimeAudioCounters())
        }
        #expect([left[0], left[1]] == [0.1, 0.2])
        #expect([right[0], right[1]] == [-0.1, -0.2])
    }

    @Test func defaultRouteTracksTheCurrentDefaultDevice() {
        let devices = [
            outputDevice(id: "usb", isDefault: false),
            outputDevice(id: "speakers", isDefault: true)
        ]

        #expect(AudioRouteResolver.outputDevice(for: .systemDefault, in: devices)?.id == "speakers")
    }

    @Test func missingDefaultDoesNotGuessAnOutput() {
        let devices = [
            outputDevice(id: "teams", transport: .virtual, isDefault: false),
            outputDevice(id: "speakers", transport: .builtIn, isDefault: false),
            outputDevice(id: "usb", transport: .usb, isDefault: false)
        ]

        #expect(AudioRouteResolver.outputDevice(for: .systemDefault, in: devices) == nil)
    }

    @Test func explicitRouteFallsBackSafelyWhenDeviceDisappears() {
        let devices = [outputDevice(id: "speakers", isDefault: true)]

        #expect(AudioRouteResolver.outputDevice(for: .device(uid: "airpods"), in: devices)?.id == "speakers")
    }

    @Test func explicitRouteRestoresWhenPreferredDeviceReturns() {
        let devices = [
            outputDevice(id: "speakers", isDefault: true),
            outputDevice(id: "airpods", isDefault: false)
        ]

        #expect(AudioRouteResolver.outputDevice(for: .device(uid: "airpods"), in: devices)?.id == "airpods")
    }

    private func outputDevice(
        id: String,
        transport: AudioDeviceTransport = .builtIn,
        isDefault: Bool
    ) -> AudioOutputDevice {
        AudioOutputDevice(
            id: id,
            name: id,
            transport: transport,
            channelCount: 2,
            nominalSampleRate: 48_000,
            isDefault: isDefault
        )
    }
}
