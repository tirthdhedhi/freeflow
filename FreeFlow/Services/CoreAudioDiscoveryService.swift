import AppKit
import CoreAudio
import Darwin
import Foundation

@MainActor
protocol AudioDiscoveryProviding: AnyObject {
    var onChange: ((AudioDiscoverySnapshot) -> Void)? { get set }
    func start() throws
    func refresh() throws
    func stop()
}

@MainActor
final class CoreAudioDiscoveryService: AudioDiscoveryProviding {
    var onChange: ((AudioDiscoverySnapshot) -> Void)?

    private let systemObject = AudioObjectID(kAudioObjectSystemObject)
    private let listenerQueue = DispatchQueue.main
    private var clockSamples: [String: (sample: Double, host: UInt64, rate: Double)] = [:]
    private let hostNanosecondsPerTick: Double = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return Double(info.numer) / Double(info.denom)
    }()
    private var serviceGeneration: UInt64 = 0
    private var isStarted = false
    private var processListenerIDs = Set<AudioObjectID>()
    private var rememberedProcessIDs = Set<AudioObjectID>()
    private var lastKnownDefaultOutputUID: String?
    private var refreshTimer: Timer?

    private lazy var hardwareListener: AudioObjectPropertyListenerBlock = { [weak self] count, addresses in
        let serviceRestarted = (0..<Int(count)).contains { addresses[$0].mSelector == kAudioHardwarePropertyServiceRestarted }
        Task { @MainActor [weak self] in
            guard let self, self.isStarted else { return }
            if serviceRestarted {
                self.serviceGeneration &+= 1
                self.stop()
                self.lastKnownDefaultOutputUID = nil
                try? self.start()
            } else { try? self.refresh() }
        }
    }
    private lazy var processStateListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        Task { @MainActor [weak self] in
            guard let self, self.isStarted else { return }
            try? self.refresh()
        }
    }

    func start() throws {
        guard !isStarted else { return }
        try addSystemListener(selector: kAudioHardwarePropertyDevices)
        do {
            try addSystemListener(selector: kAudioHardwarePropertyDefaultOutputDevice)
            try addSystemListener(selector: kAudioHardwarePropertyDefaultSystemOutputDevice)
            try addSystemListener(selector: kAudioHardwarePropertyProcessObjectList)
            try addSystemListener(selector: kAudioHardwarePropertyServiceRestarted)
        } catch {
            removeSystemListener(selector: kAudioHardwarePropertyDevices)
            removeSystemListener(selector: kAudioHardwarePropertyDefaultOutputDevice)
            removeSystemListener(selector: kAudioHardwarePropertyDefaultSystemOutputDevice)
            removeSystemListener(selector: kAudioHardwarePropertyProcessObjectList)
            removeSystemListener(selector: kAudioHardwarePropertyServiceRestarted)
            throw error
        }
        isStarted = true
        do {
            try refresh()
            startAutomaticRefresh()
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        guard isStarted else { return }
        refreshTimer?.invalidate()
        refreshTimer = nil
        removeSystemListener(selector: kAudioHardwarePropertyDevices)
        removeSystemListener(selector: kAudioHardwarePropertyDefaultOutputDevice)
        removeSystemListener(selector: kAudioHardwarePropertyDefaultSystemOutputDevice)
        removeSystemListener(selector: kAudioHardwarePropertyProcessObjectList)
        removeSystemListener(selector: kAudioHardwarePropertyServiceRestarted)
        removeProcessListeners()
        rememberedProcessIDs.removeAll()
        clockSamples.removeAll()
        isStarted = false
    }

    deinit {
        MainActor.assumeIsolated { stop() }
    }

    func refresh() throws {
        guard isStarted else { return }
        let processObjectIDs: [AudioObjectID] = try CoreAudioPropertyReader.array(
            objectID: systemObject,
            selector: kAudioHardwarePropertyProcessObjectList
        )
        synchronizeProcessListeners(with: Set(processObjectIDs))
        onChange?(AudioDiscoverySnapshot(
            outputDevices: try readOutputDevices(),
            activeProcesses: readRememberedProcesses(from: processObjectIDs),
            serviceGeneration: serviceGeneration
        ))
    }

    private func readOutputDevices() throws -> [AudioOutputDevice] {
        let deviceIDs: [AudioObjectID] = try CoreAudioPropertyReader.array(
            objectID: systemObject,
            selector: kAudioHardwarePropertyDevices
        )
        let defaultDevice: AudioObjectID = (try? CoreAudioPropertyReader.value(
            objectID: systemObject,
            as: AudioObjectID.self, selector: kAudioHardwarePropertyDefaultOutputDevice
        )) ?? kAudioObjectUnknown
        let systemDefaultDevice: AudioObjectID = (try? CoreAudioPropertyReader.value(
            objectID: systemObject,
            as: AudioObjectID.self, selector: kAudioHardwarePropertyDefaultSystemOutputDevice
        )) ?? kAudioObjectUnknown

        let discoveredDevices: [(objectID: AudioObjectID, device: AudioOutputDevice)] = deviceIDs.compactMap { deviceID in
            guard let channelCount = try? CoreAudioPropertyReader.outputChannelCount(deviceID: deviceID),
                  channelCount > 0,
                  let uid = try? CoreAudioPropertyReader.string(objectID: deviceID, selector: kAudioDevicePropertyDeviceUID),
                  !uid.hasPrefix("dev.tirthdhedhi.freeflow.capture."),
                  let name = try? CoreAudioPropertyReader.string(objectID: deviceID, selector: kAudioObjectPropertyName)
            else { return nil }
            let transportValue: UInt32 = (try? CoreAudioPropertyReader.value(
                objectID: deviceID,
                as: UInt32.self, selector: kAudioDevicePropertyTransportType
            )) ?? 0
            let sampleRate: Float64 = (try? CoreAudioPropertyReader.value(
                objectID: deviceID,
                as: Float64.self, selector: kAudioDevicePropertyNominalSampleRate
            )) ?? 0
            return (deviceID, AudioOutputDevice(
                id: uid,
                name: name,
                transport: AudioDeviceTransport(coreAudioValue: transportValue),
                channelCount: channelCount,
                nominalSampleRate: sampleRate,
                isDefault: false,
                clockDriftPPM: readClockEstimate(deviceID: deviceID, uid: uid, rate: sampleRate),
                reportedLatencyFrames: try? CoreAudioPropertyReader.value(objectID: deviceID, as: UInt32.self,
                    selector: kAudioDevicePropertyLatency, scope: kAudioDevicePropertyScopeOutput)
            ))
        }
        let connectedUIDs = Set(discoveredDevices.map { $0.device.id })
        clockSamples = clockSamples.filter { connectedUIDs.contains($0.key) }
        let resolvedDefaultUID = discoveredDevices.first(where: { $0.objectID == defaultDevice })?.device.id
            ?? discoveredDevices.first(where: { $0.objectID == systemDefaultDevice })?.device.id
            ?? lastKnownDefaultOutputUID.flatMap { knownUID in
                discoveredDevices.first(where: { $0.device.id == knownUID })?.device.id
            }
        if let resolvedDefaultUID { lastKnownDefaultOutputUID = resolvedDefaultUID }

        return discoveredDevices.map { entry in
            AudioOutputDevice(
                id: entry.device.id,
                name: entry.device.name,
                transport: entry.device.transport,
                channelCount: entry.device.channelCount,
                nominalSampleRate: entry.device.nominalSampleRate,
                isDefault: entry.device.id == resolvedDefaultUID,
                clockDriftPPM: entry.device.clockDriftPPM,
                reportedLatencyFrames: entry.device.reportedLatencyFrames
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func readClockEstimate(deviceID: AudioObjectID, uid: String, rate: Double) -> Double? {
        var timestamp = AudioTimeStamp()
        guard AudioDeviceGetCurrentTime(deviceID, &timestamp) == noErr,
              timestamp.mFlags.contains(.sampleTimeValid), timestamp.mFlags.contains(.hostTimeValid) else { return nil }
        let previous = clockSamples[uid]
        clockSamples[uid] = (timestamp.mSampleTime, timestamp.mHostTime, rate)
        guard let previous, previous.rate == rate, timestamp.mHostTime > previous.host else { return nil }
        let seconds = Double(timestamp.mHostTime - previous.host) * hostNanosecondsPerTick / 1_000_000_000
        return AudioClockRateEstimate.partsPerMillion(sampleDelta: timestamp.mSampleTime - previous.sample,
                                                     elapsedSeconds: seconds, nominalRate: rate)
    }

    private func readRememberedProcesses(from objectIDs: [AudioObjectID]) -> [AudioProcess] {
        rememberedProcessIDs.formIntersection(objectIDs)
        let processes = objectIDs.compactMap { readProcess(objectID: $0) }
        return processes.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func readProcess(objectID: AudioObjectID) -> AudioProcess? {
            let isRunningOutput: UInt32 = (try? CoreAudioPropertyReader.value(
                objectID: objectID,
                as: UInt32.self, selector: kAudioProcessPropertyIsRunningOutput
            )) ?? 0
            guard isRunningOutput != 0 || rememberedProcessIDs.contains(objectID),
                  let pid: pid_t = try? CoreAudioPropertyReader.value(
                    objectID: objectID,
                    as: pid_t.self, selector: kAudioProcessPropertyPID
                  )
            else { return nil }
            guard pid != ProcessInfo.processInfo.processIdentifier else { return nil }
            if isRunningOutput != 0 { rememberedProcessIDs.insert(objectID) }
            let bundleID = try? CoreAudioPropertyReader.string(
                objectID: objectID,
                selector: kAudioProcessPropertyBundleID
            )
            let runningApplication = NSRunningApplication(processIdentifier: pid)
            let applicationURL = owningApplicationURL(
                for: runningApplication?.bundleURL ?? executableURL(for: pid)
            )
            let owningBundle = applicationURL.flatMap(Bundle.init(url:))
            let displayName = owningBundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            let bundleName = owningBundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
            let fallbackName = bundleID?.split(separator: ".").last.map(String.init) ?? "Process \(pid)"
            let name = displayName ?? bundleName ?? runningApplication?.localizedName ?? fallbackName
            return AudioProcess(
                id: bundleID.map { "\($0):\(pid)" } ?? "pid:\(pid)",
                audioObjectID: objectID,
                processID: pid,
                bundleIdentifier: bundleID,
                name: name,
                applicationURL: applicationURL,
                isProducingAudio: isRunningOutput != 0
            )
    }

    private func startAutomaticRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in try? self?.refresh() }
        }
    }

    private func owningApplicationURL(for bundleURL: URL?) -> URL? {
        guard var candidate = bundleURL else { return nil }
        var outermostApplication: URL?
        while candidate.path != "/" {
            if candidate.pathExtension.caseInsensitiveCompare("app") == .orderedSame {
                outermostApplication = candidate
            }
            candidate.deleteLastPathComponent()
        }
        return outermostApplication ?? bundleURL
    }

    private func executableURL(for processID: pid_t) -> URL? {
        var pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = proc_pidpath(processID, &pathBuffer, UInt32(pathBuffer.count))
        guard length > 0 else { return nil }
        let bytes = pathBuffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:))
        return URL(fileURLWithPath: String(decoding: bytes, as: UTF8.self))
    }

    private func addSystemListener(selector: AudioObjectPropertySelector) throws {
        var address = propertyAddress(selector: selector)
        let status = AudioObjectAddPropertyListenerBlock(systemObject, &address, listenerQueue, hardwareListener)
        guard status == noErr else { throw CoreAudioDiscoveryError.listener(status) }
    }

    private func removeSystemListener(selector: AudioObjectPropertySelector) {
        var address = propertyAddress(selector: selector)
        AudioObjectRemovePropertyListenerBlock(systemObject, &address, listenerQueue, hardwareListener)
    }

    private func synchronizeProcessListeners(with currentIDs: Set<AudioObjectID>) {
        for objectID in processListenerIDs.subtracting(currentIDs) { removeProcessListener(objectID) }
        for objectID in currentIDs.subtracting(processListenerIDs) { addProcessListener(objectID) }
        processListenerIDs = currentIDs
    }

    private func addProcessListener(_ objectID: AudioObjectID) {
        var address = propertyAddress(selector: kAudioProcessPropertyIsRunningOutput)
        AudioObjectAddPropertyListenerBlock(objectID, &address, listenerQueue, processStateListener)
    }

    private func removeProcessListener(_ objectID: AudioObjectID) {
        var address = propertyAddress(selector: kAudioProcessPropertyIsRunningOutput)
        AudioObjectRemovePropertyListenerBlock(objectID, &address, listenerQueue, processStateListener)
    }

    private func removeProcessListeners() {
        processListenerIDs.forEach(removeProcessListener)
        processListenerIDs.removeAll()
    }

    private func propertyAddress(selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }
}
