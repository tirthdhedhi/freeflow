import Combine
import Foundation

/// Persists user intent only. Live device IDs, PIDs, and PCM never enter this store.
@MainActor
final class ApplicationAudioPreferences: ObservableObject {
    static let shared = ApplicationAudioPreferences()
    static let storageKey = "applicationAudioPreferences"

    struct Entry: Codable, Equatable {
        var name: String?
        var applicationPath: String?
        var isPinned: Bool?
        var isIgnored: Bool?
        var boost: Int? = nil
        var equalizerEnabled: Bool? = nil
        var equalizer: [Double]? = nil
        var gain: Double
        var isMuted: Bool
        /// nil means follow the current system default, not a remembered default device.
        var preferredDeviceUID: String?
        var preferredDeviceUIDs: [String]? = nil

        var controls: ApplicationAudioControls {
            let legacyBoost = gain.isFinite ? min(4, max(1, Int(ceil(min(4, max(0, gain)))))) : 1
            let multiplier = min(4, max(1, boost ?? legacyBoost))
            return ApplicationAudioControls(
                boost: multiplier,
                equalizerEnabled: equalizerEnabled ?? true,
                equalizer: equalizer ?? Array(repeating: 0, count: 10),
                gain: gain.isFinite ? min(max(gain / Double(boost == nil ? multiplier : 1), 0), 1) : 1,
                isMuted: isMuted,
                routePreference: preferredDeviceUIDs.flatMap { $0.isEmpty ? nil : .devices(uids: $0) } ?? preferredDeviceUID.map { .device(uid: $0) } ?? .systemDefault
            )
        }
    }

    private struct VersionHeader: Decodable {
        let version: Int
    }

    private struct Document: Codable {
        var version: Int = 3
        var applications: [String: Entry]
        var profiles: [String: [String: Entry]]? = nil
        var hiddenDevices: [String]? = nil
        var favoriteDevices: [String]? = nil
        var softwareVolumes: [String: Double]? = nil
        var forcedSoftwareUIDs: [String]? = nil
        var hiddenApplications: [String]? = nil
    }

    @Published private(set) var activeProfileName: String?
    @Published private(set) var statusMessage: String?
    let didChange = PassthroughSubject<Void, Never>()
    let didReset = PassthroughSubject<Void, Never>()
    @Published private(set) var hiddenApplications = Set<String>()
    @Published private(set) var forcedSoftwareUIDs = Set<String>()
    @Published private(set) var softwareVolumes: [String: Double] = [:]
    @Published private(set) var profiles: [String: [String: Entry]] = [:]
    @Published private(set) var hiddenDevices = Set<String>()
    @Published private(set) var favoriteDevices = Set<String>()
    private let defaults: UserDefaults
    @Published private(set) var entries: [String: Entry] = [:]
    private var canWrite = true

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        softwareVolumes = defaults.dictionary(forKey: "softwareOutputVolumes") as? [String: Double] ?? [:]
        hiddenDevices = Set(defaults.stringArray(forKey: "hiddenOutputUIDs") ?? [])
        favoriteDevices = Set(defaults.stringArray(forKey: "favoriteOutputUIDs") ?? [])
        if let data = defaults.data(forKey: "audioProfiles"),
           let decoded = try? JSONDecoder().decode([String: [String: Entry]].self, from: data) {
            profiles = decoded
        }
        guard let data = defaults.data(forKey: Self.storageKey) else { return }
        do {
            let header = try JSONDecoder().decode(VersionHeader.self, from: data)
            guard [1, 2, 3].contains(header.version) else {
                canWrite = false
                statusMessage = "Saved settings use a newer format. Reset them to save settings with this version."
                return
            }
            let document = try JSONDecoder().decode(Document.self, from: data)
            entries = document.applications
            profiles = document.profiles ?? profiles
            hiddenDevices = Set(document.hiddenDevices ?? Array(hiddenDevices))
            favoriteDevices = Set(document.favoriteDevices ?? Array(favoriteDevices))
            softwareVolumes = document.softwareVolumes ?? softwareVolumes
            forcedSoftwareUIDs = Set(document.forcedSoftwareUIDs ?? [])
            hiddenApplications = Set(document.hiddenApplications ?? [])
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
        activeProfileName = nil
        let uid: String?
        switch controls.routePreference {
        case .systemDefault, .devices: uid = nil
        case let .device(value): uid = value
        }
        var entry = entries[identity] ?? Entry(gain: 1, isMuted: false, preferredDeviceUID: nil)
        entry.boost = controls.boost
        entry.equalizerEnabled = controls.equalizerEnabled
        entry.equalizer = controls.equalizer
        entry.gain = controls.gain
        entry.isMuted = controls.isMuted
        entry.preferredDeviceUID = uid
        if case let .devices(uids) = controls.routePreference { entry.preferredDeviceUIDs = uids }
        else { entry.preferredDeviceUIDs = nil }
        entries[identity] = entry
        persist()
    }

    func remember(_ process: AudioProcess) {
        guard canWrite, let key = Self.identity(for: process) else { return }
        var entry = entries[key] ?? Entry(gain: 1, isMuted: false, preferredDeviceUID: nil)
        guard entry.name != process.name || entry.applicationPath != process.applicationURL?.path else { return }
        entry.name = process.name
        entry.applicationPath = process.applicationURL?.path
        entries[key] = entry
        persist()
    }

    func setPinned(_ pinned: Bool, for key: String) {
        guard canWrite, var entry = entries[key] else { return }
        activeProfileName = nil
        entry.isPinned = pinned
        entries[key] = entry
        persist()
        didChange.send()
    }

    func setIgnored(_ ignored: Bool, for key: String) {
        guard canWrite, var entry = entries[key] else { return }
        activeProfileName = nil
        entry.isIgnored = ignored
        entries[key] = entry
        persist()
        didChange.send()
    }

    func edit(_ controls: ApplicationAudioControls, for key: String) {
        save(controls, for: key)
        didChange.send()
    }

    func remove(_ key: String) {
        guard canWrite else { return }
        activeProfileName = nil
        hiddenApplications.remove(key)
        entries.removeValue(forKey: key)
        persist()
        didChange.send()
    }

    private func persist() {
        guard canWrite else { return }
        do {
            let data = try JSONEncoder().encode(Document(applications: entries, profiles: profiles, hiddenDevices: Array(hiddenDevices).sorted(), favoriteDevices: Array(favoriteDevices).sorted(), softwareVolumes: softwareVolumes, forcedSoftwareUIDs: Array(forcedSoftwareUIDs).sorted(), hiddenApplications: Array(hiddenApplications).sorted()))
            defaults.set(data, forKey: Self.storageKey)
            for key in ["audioProfiles", "hiddenOutputUIDs", "favoriteOutputUIDs", "softwareOutputVolumes"] {
                defaults.removeObject(forKey: key)
            }
            statusMessage = nil
        } catch {
            statusMessage = "Changes could not be saved. Current controls remain active."
        }
    }

    func saveProfile(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canWrite, !trimmed.isEmpty else { return }
        profiles[trimmed] = entries
        activeProfileName = trimmed
        persistProfiles()
    }

    func applyProfile(named name: String) {
        guard canWrite, let profile = profiles[name] else { return }
        entries = profile
        activeProfileName = name
        persist()
        didChange.send()
    }

    func deleteProfile(named name: String) {
        guard canWrite else { return }
        profiles.removeValue(forKey: name)
        if activeProfileName == name { activeProfileName = nil }
        persistProfiles()
    }

    private func persistProfiles() {
        persist()
    }

    func useSoftwareVolume(_ enabled: Bool, uid: String) {
        guard canWrite else { return }
        if enabled { forcedSoftwareUIDs.insert(uid) }
        else { forcedSoftwareUIDs.remove(uid); softwareVolumes.removeValue(forKey: uid) }
        persist()
        didChange.send()
    }

    func setSoftwareVolume(_ gain: Double, uid: String) {
        guard canWrite, gain.isFinite else { return }
        forcedSoftwareUIDs.insert(uid)
        softwareVolumes[uid] = min(max(gain, 0), 1)
        persist()
        didChange.send()
    }

    func setApplicationHidden(_ hidden: Bool, identity: String) {
        guard canWrite else { return }
        if hidden { hiddenApplications.insert(identity) } else { hiddenApplications.remove(identity) }
        persist()
    }

    func setDeviceHidden(_ hidden: Bool, uid: String) {
        guard canWrite else { return }
        if hidden { hiddenDevices.insert(uid) } else { hiddenDevices.remove(uid) }
        persist()
    }

    func setDeviceFavorite(_ favorite: Bool, uid: String) {
        guard canWrite else { return }
        if favorite { favoriteDevices.insert(uid) } else { favoriteDevices.remove(uid) }
        persist()
    }

    func reset() {
        defaults.removeObject(forKey: Self.storageKey)
        activeProfileName = nil
        entries.removeAll()
        profiles.removeAll()
        hiddenDevices.removeAll()
        hiddenApplications.removeAll()
        favoriteDevices.removeAll()
        softwareVolumes.removeAll()
        forcedSoftwareUIDs.removeAll()
        for key in ["audioProfiles", "hiddenOutputUIDs", "favoriteOutputUIDs", "softwareOutputVolumes"] {
            defaults.removeObject(forKey: key)
        }
        canWrite = true
        statusMessage = nil
        didReset.send()
    }
}
