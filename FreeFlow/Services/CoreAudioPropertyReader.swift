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
        let devices: [AudioObjectID] = try array(objectID: AudioObjectID(kAudioObjectSystemObject), selector: kAudioHardwarePropertyDevices)
        guard let device = devices.first(where: {
            (try? string(objectID: $0, selector: kAudioDevicePropertyDeviceUID)) == uid
        }) else { return nil }
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var settable = DarwinBoolean(false)
        let status = AudioObjectIsPropertySettable(device, &address, &settable)
        guard status == noErr, settable.boolValue else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let readStatus = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        guard readStatus == noErr else { throw CoreAudioDiscoveryError.propertyRead(readStatus) }
        if let newValue {
            guard newValue.isFinite else { return value }
            value = min(max(newValue, 0), 1)
            let writeStatus = AudioObjectSetPropertyData(device, &address, 0, nil, size, &value)
            guard writeStatus == noErr else { throw CoreAudioDiscoveryError.propertyRead(writeStatus) }
        }
        return value
    }
}
