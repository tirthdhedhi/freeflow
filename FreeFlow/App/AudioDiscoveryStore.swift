import Combine
import Foundation

@MainActor
final class AudioDiscoveryStore: ObservableObject {
    enum State: Equatable {
        case loading
        case ready
        case failed(String)
    }

    @Published private(set) var snapshot = AudioDiscoverySnapshot.empty
    @Published private(set) var state = State.loading

    private let service: AudioDiscoveryProviding

    init(service: AudioDiscoveryProviding = CoreAudioDiscoveryService()) {
        self.service = service
    }

    func start() {
        guard service.onChange == nil else { return }
        service.onChange = { [weak self] snapshot in
            self?.snapshot = snapshot
            self?.state = .ready
        }
        do {
            try service.start()
        } catch {
            state = .failed("Audio discovery could not start (\(error)).")
            service.onChange = nil
        }
    }

    func refresh() {
        guard service.onChange != nil else {
            start()
            return
        }
        state = .loading
        do {
            try service.refresh()
        } catch {
            state = .failed("Audio discovery could not refresh (\(error)).")
        }
    }

    func stop() {
        service.stop()
        service.onChange = nil
    }
}
