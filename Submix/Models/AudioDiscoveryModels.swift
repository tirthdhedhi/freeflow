import CoreAudio
import Foundation

struct AudioOutputDevice: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let transport: AudioDeviceTransport
    let channelCount: Int
    let nominalSampleRate: Double
    let isDefault: Bool
    var clockDriftPPM: Double? = nil
    var reportedLatencyFrames: UInt32? = nil

    /// SF Symbol chosen from the device name when possible, otherwise the transport default.
    var symbolName: String {
        Self.symbolName(forName: name, transport: transport)
    }

    /// Pure name + transport → SF Symbol mapping (unit-testable without a live device).
    static func symbolName(forName name: String, transport: AudioDeviceTransport) -> String {
        if name.contains("AirPods Pro") { return "airpodspro" }
        if name.contains("AirPods Max") { return "airpodsmax" }
        if name.contains("AirPods") { return "airpods.gen3" }

        if name.contains("HomePod mini") { return "homepodmini" }
        if name.contains("HomePod") { return "homepod" }
        if name.contains("Apple TV") { return "appletv" }
        if name.contains("Beats") { return "beats.headphones" }

        if name.contains("MacBook") { return "laptopcomputer" }
        if name.contains("Mac Studio") { return "macstudio" }
        if name.contains("Mac mini") { return "macmini" }
        if name.contains("iMac") { return "desktopcomputer" }
        if name.contains("Studio Display") || name.contains("Pro Display XDR") { return "display" }

        return transport.symbolName
    }
}

enum AudioDeviceTransport: String, Equatable, Sendable {
    case builtIn = "Built-in"
    case bluetooth = "Bluetooth"
    case usb = "USB"
    case hdmi = "HDMI"
    case displayPort = "DisplayPort"
    case airPlay = "AirPlay"
    case virtual = "Virtual"
    case aggregate = "Aggregate"
    case thunderbolt = "Thunderbolt"
    case other = "Other"

    init(coreAudioValue: UInt32) {
        switch coreAudioValue {
        case kAudioDeviceTransportTypeBuiltIn: self = .builtIn
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: self = .bluetooth
        case kAudioDeviceTransportTypeUSB: self = .usb
        case kAudioDeviceTransportTypeHDMI: self = .hdmi
        case kAudioDeviceTransportTypeDisplayPort: self = .displayPort
        case kAudioDeviceTransportTypeAirPlay: self = .airPlay
        case kAudioDeviceTransportTypeVirtual: self = .virtual
        case kAudioDeviceTransportTypeAggregate: self = .aggregate
        case kAudioDeviceTransportTypeThunderbolt: self = .thunderbolt
        default: self = .other
        }
    }

    /// Transport-only fallback when the device name does not identify a known product.
    var symbolName: String {
        switch self {
        case .builtIn: "laptopcomputer"
        case .bluetooth: "headphones"
        case .usb: "hifispeaker"
        case .hdmi, .displayPort: "display"
        case .airPlay: "airplayaudio"
        case .virtual: "waveform.path"
        case .aggregate: "square.stack.3d.up"
        case .thunderbolt: "bolt.horizontal"
        case .other: "speaker.wave.2"
        }
    }
}

struct AudioProcess: Identifiable, Equatable, Sendable {
    let id: String
    let audioObjectID: AudioObjectID
    let processID: pid_t
    let bundleIdentifier: String?
    let name: String
    let applicationURL: URL?
    let isProducingAudio: Bool
}

struct AudioDiscoverySnapshot: Equatable, Sendable {
    var outputDevices: [AudioOutputDevice]
    var activeProcesses: [AudioProcess]
    var serviceGeneration: UInt64 = 0

    static let empty = AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [])
}

struct AudioClockRateEstimate {
    static func partsPerMillion(sampleDelta: Double, elapsedSeconds: Double, nominalRate: Double) -> Double? {
        guard sampleDelta > 0, elapsedSeconds >= 0.5, elapsedSeconds <= 10, nominalRate > 0 else { return nil }
        let ppm = ((sampleDelta / elapsedSeconds) / nominalRate - 1) * 1_000_000
        guard ppm.isFinite, abs(ppm) < 50_000 else { return nil }
        return ppm
    }
}
