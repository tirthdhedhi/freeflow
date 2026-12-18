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
            "System Audio Recording permission was denied. Enable FreeFlow in System Settings > Privacy & Security > Screen & System Audio Recording."
        case .unsupportedFormat:
            "The selected application's audio format is not supported."
        case .noAudioReceived:
            "FreeFlow could not receive audio from this application. Playback was restored; check System Audio Recording permission and retry."
        case let .coreAudio(operation, status):
            "\(operation) failed with Core Audio status \(status)."
        }
    }
}

struct AudioCaptureSelection: Equatable, Sendable {
    let processObjectID: AudioObjectID
    let processID: pid_t
    let outputDeviceUID: String
}

struct ApplicationAudioControls: Equatable, Sendable {
    var gain: Double = 1
    var isMuted = false
    var routePreference = AudioRoutePreference.systemDefault
    var activeOutputDeviceUID: String?
}

enum AudioRoutePreference: Hashable, Sendable {
    case systemDefault
    case device(uid: String)
}

enum AudioRouteResolver {
    static func outputDevice(
        for preference: AudioRoutePreference,
        in devices: [AudioOutputDevice]
    ) -> AudioOutputDevice? {
        switch preference {
        case .systemDefault:
            return devices.first(where: \.isDefault)
                ?? devices.first(where: { $0.transport == .builtIn })
        case let .device(uid):
            return devices.first(where: { $0.id == uid })
                ?? devices.first(where: \.isDefault)
                ?? devices.first(where: { $0.transport == .builtIn })
                ?? devices.first
        }
    }
}
