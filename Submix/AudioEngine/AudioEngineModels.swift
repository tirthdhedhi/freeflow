import CoreAudio
import Foundation

enum AudioCaptureState: Equatable, Sendable {
    case idle
    case preparing
    case running(AudioCaptureStatistics)
    case stopping
    case failed(AudioCaptureFailure)
}

struct AudioCaptureStatistics: Equatable, Sendable {
    let callbackCount: UInt64
    let frameCount: UInt64
    let sampleRate: Double
    let channelCount: UInt32
    var peak: Double = 0
    var clippedSamples: UInt64 = 0
    var renderOverloads: UInt64 = 0
}

enum AudioCaptureFailure: Error, Equatable, Sendable, CustomStringConvertible {
    case invalidSelection
    case permissionDenied
    case unsupportedFormat
    case noAudioReceived
    case coreAudio(operation: String, status: OSStatus)

    var description: String {
        switch self {
        case .invalidSelection:
            "The selected application or output device is unavailable."
        case .permissionDenied:
            "System Audio Recording permission was denied. Enable Submix in System Settings > Privacy & Security > Screen & System Audio Recording."
        case .unsupportedFormat:
            "The selected application's audio format is not supported."
        case .noAudioReceived:
            "Submix could not receive audio from this application. Playback was restored; check System Audio Recording permission and retry."
        case let .coreAudio(operation, status):
            "\(operation) failed with Core Audio status \(status)."
        }
    }
}

struct AudioCaptureSelection: Equatable, Sendable {
    let processObjectID: AudioObjectID
    let processID: pid_t
    let outputDeviceUID: String
    var additionalOutputDeviceUIDs: [String] = []
}

struct ApplicationAudioControls: Equatable, Sendable {
    var boost: Int = 1
    var equalizerEnabled = true
    var effectiveGain: Double { min(1, max(0, gain)) * Double(min(4, max(1, boost))) }
    var effectiveEqualizer: [Double] { equalizerEnabled ? equalizer : Array(repeating: 0, count: 10) }
    var equalizer: [Double] = Array(repeating: 0, count: 10)
    var gain: Double = 1
    var isMuted = false
    var routePreference = AudioRoutePreference.systemDefault
    var activeOutputDeviceUID: String?
    var activeOutputDeviceUIDs: [String] = []
}

enum AudioRoutePreference: Hashable, Sendable {
    case systemDefault
    case device(uid: String)
    case devices(uids: [String])
}

enum AudioRouteResolver {
    static func outputDevices(for preference: AudioRoutePreference, in devices: [AudioOutputDevice]) -> [AudioOutputDevice] {
        if case let .devices(uids) = preference {
            var seen = Set<String>()
            let available = uids.compactMap { uid -> AudioOutputDevice? in
                guard seen.insert(uid).inserted else { return nil }
                return devices.first { $0.id == uid }
            }
            if !available.isEmpty { return available }
            return outputDevice(for: .systemDefault, in: devices).map { [$0] } ?? []
        }
        return outputDevice(for: preference, in: devices).map { [$0] } ?? []
    }

    static func outputDevice(
        for preference: AudioRoutePreference,
        in devices: [AudioOutputDevice]
    ) -> AudioOutputDevice? {
        switch preference {
        case .systemDefault:
            return devices.first(where: \.isDefault)
        case let .devices(uids):
            return outputDevices(for: .devices(uids: uids), in: devices).first
        case let .device(uid):
            return devices.first(where: { $0.id == uid })
                ?? devices.first(where: \.isDefault)
                ?? devices.first(where: { $0.transport == .builtIn })
                ?? devices.first
        }
    }
}

struct AudioAutomationCommand: Equatable {
    let action: String
    let applicationIdentity: String?
    let value: String?

    init?(url: URL) {
        guard url.scheme?.lowercased() == "submix", let host = url.host,
              ["volume", "mute", "route", "profile"].contains(host),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        let items = components.queryItems ?? []
        guard Set(items.map(\.name)).count == items.count,
              items.allSatisfy({ ["app", "value"].contains($0.name) }) else { return nil }
        action = host
        applicationIdentity = items.first { $0.name == "app" }?.value.map { "bundle:\($0)" }
        value = items.first { $0.name == "value" }?.value
        guard value != nil, host == "profile" || applicationIdentity != nil else { return nil }
    }
}

struct AudioRoutingDraft: Equatable {
    var selectedUIDs: Set<String>

    init(preference: AudioRoutePreference) {
        switch preference {
        case .systemDefault: selectedUIDs = []
        case let .device(uid): selectedUIDs = [uid]
        case let .devices(uids): selectedUIDs = Set(uids)
        }
    }

    var preference: AudioRoutePreference? {
        let uids = selectedUIDs.sorted()
        guard let first = uids.first else { return nil }
        return uids.count == 1 ? .device(uid: first) : .devices(uids: uids)
    }
}
