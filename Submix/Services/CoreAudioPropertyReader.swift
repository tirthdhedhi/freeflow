import CoreAudio
import Foundation

enum CoreAudioPropertyReader {
    static func value<T>(
        objectID: AudioObjectID,
        as type: T.Type,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) throws -> T {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size = UInt32(MemoryLayout<T>.size)
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { pointer.deallocate() }
        let status = AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, pointer)
        guard status == noErr else { throw CoreAudioDiscoveryError.propertyRead(status) }
        return pointer.move()
    }

    static func array<T>(
        objectID: AudioObjectID,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) throws -> [T] {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(objectID, &address, 0, nil, &size)
        guard status == noErr else { throw CoreAudioDiscoveryError.propertyRead(status) }
        guard size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<T>.size
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: count)
        defer { pointer.deallocate() }
        status = AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, pointer)
        guard status == noErr else { throw CoreAudioDiscoveryError.propertyRead(status) }
        return Array(UnsafeBufferPointer(start: pointer, count: count))
    }

    static func string(
        objectID: AudioObjectID,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) throws -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        let status = AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, &value)
        guard status == noErr, let value else { throw CoreAudioDiscoveryError.propertyRead(status) }
        return value.takeRetainedValue() as String
    }

    static func outputChannelCount(deviceID: AudioObjectID) throws -> Int {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size)
        guard status == noErr else { throw CoreAudioDiscoveryError.propertyRead(status) }
        let pointer = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { pointer.deallocate() }
        status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, pointer)
        guard status == noErr else { throw CoreAudioDiscoveryError.propertyRead(status) }
        let buffers = UnsafeMutableAudioBufferListPointer(pointer.assumingMemoryBound(to: AudioBufferList.self))
        return buffers.reduce(0) { $0 + Int($1.mNumberChannels) }
    }
}

enum CoreAudioDiscoveryError: Error, Equatable {
    case propertyRead(OSStatus)
    case listener(OSStatus)
}

extension CoreAudioPropertyReader {
    static func outputVolume(uid: String, newValue: Float32? = nil) throws -> Float32? {
        try deviceVolume(uid: uid, scope: kAudioDevicePropertyScopeOutput, newValue: newValue)
    }

    static func deviceVolume(uid: String, scope: AudioObjectPropertyScope, newValue: Float32? = nil) throws -> Float32? {
        let devices: [AudioObjectID] = try array(objectID: AudioObjectID(kAudioObjectSystemObject), selector: kAudioHardwarePropertyDevices)
        guard let device = devices.first(where: {
            (try? string(objectID: $0, selector: kAudioDevicePropertyDeviceUID)) == uid
        }) else { return nil }
        // Some devices expose only per-channel scalar controls, not a master scalar.
        let channelCount = scope == kAudioDevicePropertyScopeOutput ? (try? outputChannelCount(deviceID: device)) ?? 2 : 2
        let elements = [AudioObjectPropertyElement(kAudioObjectPropertyElementMain)] + (1...max(1, channelCount)).map { AudioObjectPropertyElement($0) }
        var values: [Float32] = []
        for element in elements {
            var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: scope, mElement: element)
            guard AudioObjectHasProperty(device, &address) else { continue }
            var value: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            let readStatus = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
            guard readStatus == noErr else { continue }
            if let newValue, newValue.isFinite {
                var settable = DarwinBoolean(false)
                let status = AudioObjectIsPropertySettable(device, &address, &settable)
                guard status == noErr, settable.boolValue else { continue }
                value = min(max(newValue, 0), 1)
                let writeStatus = AudioObjectSetPropertyData(device, &address, 0, nil, size, &value)
                guard writeStatus == noErr else { throw CoreAudioDiscoveryError.propertyRead(writeStatus) }
                var muteAddress = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: scope, mElement: element)
                if value > 0, AudioObjectHasProperty(device, &muteAddress) {
                    var mutable = DarwinBoolean(false)
                    if AudioObjectIsPropertySettable(device, &muteAddress, &mutable) == noErr, mutable.boolValue {
                        var unmuted: UInt32 = 0
                        let muteStatus = AudioObjectSetPropertyData(device, &muteAddress, 0, nil, UInt32(MemoryLayout<UInt32>.size), &unmuted)
                        guard muteStatus == noErr else { throw CoreAudioDiscoveryError.propertyRead(muteStatus) }
                    }
                }
            }
            values.append(value)
            if element == kAudioObjectPropertyElementMain { break }
        }
        guard !values.isEmpty else { return nil }
        var muteAddress = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var muted: UInt32 = 0
        var muteSize = UInt32(MemoryLayout<UInt32>.size)
        if AudioObjectHasProperty(device, &muteAddress), AudioObjectGetPropertyData(device, &muteAddress, 0, nil, &muteSize, &muted) == noErr, muted != 0 { return 0 }
        return values.reduce(0, +) / Float32(values.count)
    }
}

struct MixerInputDevice: Identifiable {
    let id: String
    let name: String
    let isDefault: Bool
}

extension CoreAudioPropertyReader {
    static func mixerInputs() throws -> [MixerInputDevice] {
        let devices: [AudioObjectID] = try array(objectID: AudioObjectID(kAudioObjectSystemObject), selector: kAudioHardwarePropertyDevices)
        let current: AudioObjectID = (try? value(objectID: AudioObjectID(kAudioObjectSystemObject), as: AudioObjectID.self, selector: kAudioHardwarePropertyDefaultInputDevice)) ?? 0
        return devices.compactMap { device in
            let streams: [AudioObjectID] = (try? array(objectID: device, selector: kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeInput)) ?? []
            guard !streams.isEmpty,
                  let uid = try? string(objectID: device, selector: kAudioDevicePropertyDeviceUID),
                  !uid.hasPrefix("dev.tirthdhedhi.submix.capture."),
                  let name = try? string(objectID: device, selector: kAudioObjectPropertyName) else { return nil }
            return MixerInputDevice(id: uid, name: name, isDefault: device == current)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func selectDefaultDevice(uid: String, input: Bool) throws {
        let devices: [AudioObjectID] = try array(objectID: AudioObjectID(kAudioObjectSystemObject), selector: kAudioHardwarePropertyDevices)
        guard let device = devices.first(where: { (try? string(objectID: $0, selector: kAudioDevicePropertyDeviceUID)) == uid }) else { throw CoreAudioDiscoveryError.propertyRead(kAudioHardwareBadDeviceError) }
        var address = AudioObjectPropertyAddress(mSelector: input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var selected = device
        let status = AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &selected)
        guard status == noErr else { throw CoreAudioDiscoveryError.propertyRead(status) }
    }
}
