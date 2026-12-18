import CoreAudio
import Foundation

struct AudioOutputDevice: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let transport: AudioDeviceTransport
    let channelCount: Int
    let nominalSampleRate: Double
    let isDefault: Bool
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

    static let empty = AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [])
}
