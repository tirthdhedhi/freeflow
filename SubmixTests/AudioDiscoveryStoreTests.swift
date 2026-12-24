import Testing
import CoreAudio
import Foundation
@testable import Submix

@MainActor
struct AudioDiscoveryStoreTests {
    @Test func inputMetadataUsesStableNonemptyIdentities() throws {
        let inputs = try CoreAudioPropertyReader.mixerInputs()
        #expect(Set(inputs.map(\.id)).count == inputs.count)
        #expect(inputs.allSatisfy { !$0.id.isEmpty && !$0.name.isEmpty })
    }

    @Test(arguments: [false, true]) func invalidDefaultSelectionPreservesSystemDevice(input: Bool) throws {
        let selector = input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice
        let before: AudioObjectID = try CoreAudioPropertyReader.value(objectID: AudioObjectID(kAudioObjectSystemObject), as: AudioObjectID.self, selector: selector)
        do {
            try CoreAudioPropertyReader.selectDefaultDevice(uid: "missing-\(UUID().uuidString)", input: input)
            Issue.record("Expected missing device to be rejected")
        } catch let error as CoreAudioDiscoveryError {
            #expect(error == .propertyRead(kAudioHardwareBadDeviceError))
        }
        let after: AudioObjectID = try CoreAudioPropertyReader.value(objectID: AudioObjectID(kAudioObjectSystemObject), as: AudioObjectID.self, selector: selector)
        #expect(before == after)
    }

    @Test func clockEstimateRejectsDiscontinuitiesAndReportsRateOffset() {
        let ppm = AudioClockRateEstimate.partsPerMillion(sampleDelta: 48004.8, elapsedSeconds: 1, nominalRate: 48000)!
        #expect(abs(ppm - 100) < 0.001)
        #expect(AudioClockRateEstimate.partsPerMillion(sampleDelta: -1, elapsedSeconds: 1, nominalRate: 48000) == nil)
        #expect(AudioClockRateEstimate.partsPerMillion(sampleDelta: 48000, elapsedSeconds: 0.01, nominalRate: 48000) == nil)
        #expect(AudioClockRateEstimate.partsPerMillion(sampleDelta: .infinity, elapsedSeconds: 1, nominalRate: 48000) == nil)
    }

    @Test func startsPublishesChangesAndStops() throws {
        let service = FakeDiscoveryService()
        let store = AudioDiscoveryStore(service: service)
        store.start()

        #expect(service.startCount == 1)
        let device = AudioOutputDevice(
            id: "device-uid",
            name: "Speakers",
            transport: .builtIn,
            channelCount: 2,
            nominalSampleRate: 48_000,
            isDefault: true
        )
        service.onChange?(AudioDiscoverySnapshot(outputDevices: [device], activeProcesses: []))
        #expect(store.snapshot.outputDevices == [device])
        #expect(store.state == .ready)

        store.refresh()
        #expect(store.state == .loading)
        #expect(service.refreshCount == 1)

        store.stop()
        #expect(service.stopCount == 1)
        #expect(service.onChange == nil)
    }

    @Test func reportsStartupFailure() {
        let service = FakeDiscoveryService(startError: .listener(-1))
        let store = AudioDiscoveryStore(service: service)
        store.start()
        guard case .failed = store.state else {
            Issue.record("Expected failed discovery state")
            return
        }
        #expect(service.onChange == nil)
    }

    @Test func coreAudioServiceEnumeratesAndStops() throws {
        let service = CoreAudioDiscoveryService()
        var receivedSnapshot: AudioDiscoverySnapshot?
        service.onChange = { receivedSnapshot = $0 }
        try service.start()
        defer { service.stop() }

        #expect(receivedSnapshot != nil)
    }
}

@MainActor
private final class FakeDiscoveryService: AudioDiscoveryProviding {
    var onChange: ((AudioDiscoverySnapshot) -> Void)?
    var startCount = 0
    var stopCount = 0
    var refreshCount = 0
    let startError: CoreAudioDiscoveryError?

    init(startError: CoreAudioDiscoveryError? = nil) {
        self.startError = startError
    }

    func start() throws {
        startCount += 1
        if let startError { throw startError }
    }

    func stop() {
        stopCount += 1
    }

    func refresh() throws {
        refreshCount += 1
    }
}
