import Combine
import Foundation

@MainActor
final class AudioDiscoveryStore: ObservableObject {
    @Published private(set) var snapshot = AudioDiscoverySnapshot.empty
    @Published private(set) var errorMessage: String?

    private let service: AudioDiscoveryProviding

    init(service: AudioDiscoveryProviding = CoreAudioDiscoveryService()) {
        self.service = service
    }

    func start() {
        guard service.onChange == nil else { return }
        service.onChange = { [weak self] snapshot in
            self?.snapshot = snapshot
            self?.errorMessage = nil
        }
        do {
            try service.start()
        } catch {
            errorMessage = "Audio discovery could not start (\(error))."
            service.onChange = nil
        }
    }

    func stop() {
        service.stop()
        service.onChange = nil
    }
}
