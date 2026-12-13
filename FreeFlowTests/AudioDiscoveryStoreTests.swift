import Testing
@testable import FreeFlow

@MainActor
struct AudioDiscoveryStoreTests {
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

        store.stop()
        #expect(service.stopCount == 1)
        #expect(service.onChange == nil)
    }

    @Test func reportsStartupFailure() {
        let service = FakeDiscoveryService(startError: .listener(-1))
        let store = AudioDiscoveryStore(service: service)
        store.start()
        #expect(store.errorMessage != nil)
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
}
