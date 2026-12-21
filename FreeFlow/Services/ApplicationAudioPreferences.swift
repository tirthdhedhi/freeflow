import Combine
import Foundation

/// Persists user intent only. Live device IDs, PIDs, and PCM never enter this store.
@MainActor
final class ApplicationAudioPreferences: ObservableObject {
    static let shared = ApplicationAudioPreferences()
    static let storageKey = "applicationAudioPreferences"

    struct Entry: Codable, Equatable {
        var gain: Double
        var isMuted: Bool
        /// nil means follow the current system default, not a remembered default device.
        var preferredDeviceUID: String?

        var controls: ApplicationAudioControls {
            ApplicationAudioControls(
                gain: gain.isFinite ? min(max(gain, 0), 1) : 1,
                isMuted: isMuted,
                routePreference: preferredDeviceUID.map { .device(uid: $0) } ?? .systemDefault
            )
        }
    }

    private struct VersionHeader: Decodable {
        let version: Int
    }

    private struct Document: Codable {
        var version: Int = 1
        var applications: [String: Entry]
    }

    @Published private(set) var statusMessage: String?
    let didReset = PassthroughSubject<Void, Never>()
    private let defaults: UserDefaults
    private var entries: [String: Entry] = [:]
    private var canWrite = true

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.storageKey) else { return }
        do {
            let header = try JSONDecoder().decode(VersionHeader.self, from: data)
            guard header.version == 1 else {
                canWrite = false
                statusMessage = "Saved settings use a newer format. Reset them to save settings with this version."
                return
            }
            entries = try JSONDecoder().decode(Document.self, from: data).applications
        } catch {
            statusMessage = "Saved settings could not be read. Default controls are in use."
        }
    }

    static func identity(for process: AudioProcess) -> String? {
        if let url = process.applicationURL {
            if let identifier = Bundle(url: url)?.bundleIdentifier, !identifier.isEmpty {
                return "bundle:\(identifier)"
            }
            return "path:\(url.standardizedFileURL.path)"
        }
        if let identifier = process.bundleIdentifier, !identifier.isEmpty {
            return "bundle:\(identifier)"
        }
        // Unknown processes stay session-only rather than risking PID reuse.
        return nil
    }

    func controls(for identity: String?) -> ApplicationAudioControls {
        guard let identity else { return ApplicationAudioControls() }
        return entries[identity]?.controls ?? ApplicationAudioControls()
    }

    func save(_ controls: ApplicationAudioControls, for identity: String?) {
        guard canWrite, let identity else { return }
        let uid: String?
        switch controls.routePreference {
        case .systemDefault: uid = nil
        case let .device(value): uid = value
        }
        entries[identity] = Entry(gain: controls.gain, isMuted: controls.isMuted, preferredDeviceUID: uid)
        do {
            let data = try JSONEncoder().encode(Document(applications: entries))
            defaults.set(data, forKey: Self.storageKey)
            statusMessage = nil
        } catch {
            statusMessage = "Changes could not be saved. Current controls remain active."
        }
    }

    func reset() {
        defaults.removeObject(forKey: Self.storageKey)
        entries.removeAll()
        canWrite = true
        statusMessage = nil
        didReset.send()
    }
}
