import Combine
import CoreAudio
import Foundation

@MainActor
final class AudioCaptureStore: ObservableObject {
    @Published private(set) var states: [pid_t: AudioCaptureState] = [:]
    @Published private(set) var controls: [pid_t: ApplicationAudioControls] = [:]

    private var sessions: [pid_t: ProcessTapCaptureSession] = [:]
    private var statisticsTimer: Timer?
    private var attemptedProcessIDs = Set<pid_t>()
    private var previousCallbackCounts: [pid_t: UInt64] = [:]
    private var emptyCallbackPolls: [pid_t: Int] = [:]
    private var latestSnapshot = AudioDiscoverySnapshot.empty

    private let preferences: ApplicationAudioPreferences
    private var identities: [pid_t: String] = [:]
    private var changeSubscription: AnyCancellable?
    private var resetSubscription: AnyCancellable?

    init(preferences: ApplicationAudioPreferences = .shared) {
        self.preferences = preferences
        changeSubscription = preferences.didChange.sink { [weak self] in
            guard let self else { return }
            for id in Array(self.controls.keys) {
                var value = preferences.controls(for: self.identities[id])
                value.activeOutputDeviceUID = self.controls[id]?.activeOutputDeviceUID
                value.activeOutputDeviceUIDs = self.controls[id]?.activeOutputDeviceUIDs ?? []
                self.controls[id] = value
                self.applyControls(for: id)
            }
            self.attemptedProcessIDs.removeAll()
            self.reconcile(snapshot: self.latestSnapshot)
        }
        resetSubscription = preferences.didReset.sink { [weak self] in
            self?.resetControls()
        }
    }

    private func restoreControls(for process: AudioProcess) {
        preferences.remember(process)
        let identity = ApplicationAudioPreferences.identity(for: process)
        if controls[process.processID] == nil || identities[process.processID] != identity {
            identities[process.processID] = identity
            controls[process.processID] = preferences.controls(for: identity)
        }
    }

    private func saveAndApply(_ value: ApplicationAudioControls, for processID: pid_t) {
        let identity = identities[processID]
        preferences.save(value, for: identity)
        let matchingIDs = identity.map { key in identities.filter { $0.value == key }.map(\.key) } ?? [processID]
        for id in matchingIDs {
            var updated = value
            updated.activeOutputDeviceUID = controls[id]?.activeOutputDeviceUID
            updated.activeOutputDeviceUIDs = controls[id]?.activeOutputDeviceUIDs ?? []
            controls[id] = updated
            applyControls(for: id)
        }
    }

    private func resetControls() {
        for id in Array(controls.keys) {
            var value = ApplicationAudioControls()
            value.activeOutputDeviceUID = controls[id]?.activeOutputDeviceUID
            controls[id] = value
            applyControls(for: id)
        }
        reconcileRoutes(for: latestSnapshot.activeProcesses, outputDevices: latestSnapshot.outputDevices)
    }

    func start(process: AudioProcess, outputDevices: [AudioOutputDevice]) {
        guard sessions[process.processID] == nil, !isIgnored(process) else { return }
        restoreControls(for: process)
        attemptedProcessIDs.insert(process.processID)

        let currentControls = controls(for: process.processID)
        let destinations = AudioRouteResolver.outputDevices(for: currentControls.routePreference, in: outputDevices)
        guard let outputDevice = destinations.first else {
            states[process.processID] = .failed(.invalidSelection)
            return
        }

        var control = currentControls
        control.activeOutputDeviceUID = outputDevice.id
        control.activeOutputDeviceUIDs = destinations.map(\.id)
        controls[process.processID] = control
        states[process.processID] = .preparing

        let session = ProcessTapCaptureSession()
        do {
            try session.start(selection: AudioCaptureSelection(
                processObjectID: process.audioObjectID,
                processID: process.processID,
                outputDeviceUID: outputDevice.id,
                additionalOutputDeviceUIDs: Array(destinations.dropFirst()).map(\.id)
            ), equalizer: currentControls.effectiveEqualizer, initialGain: currentControls.effectiveGain, muted: currentControls.isMuted, outputVolumes: preferences.softwareVolumes)
            sessions[process.processID] = session
            applyControls(for: process.processID)
            states[process.processID] = .running(session.statistics())
            emptyCallbackPolls[process.processID] = 0
            startStatisticsTimerIfNeeded()
        } catch let failure as AudioCaptureFailure {
            states[process.processID] = .failed(failure)
        } catch {
            states[process.processID] = .failed(
                .coreAudio(operation: "Start capture", status: kAudioHardwareUnspecifiedError)
            )
        }
    }

    func retry(process: AudioProcess) {
        stop(processID: process.processID)
        attemptedProcessIDs.remove(process.processID)
        if process.isProducingAudio { start(process: process, outputDevices: latestSnapshot.outputDevices) }
    }

    func prepareForRecovery() {
        stop()
        attemptedProcessIDs.removeAll()
    }

    func stop() {
        statisticsTimer?.invalidate()
        statisticsTimer = nil
        for (processID, session) in sessions {
            states[processID] = .stopping
            session.stop()
            states[processID] = .idle
        }
        sessions.removeAll()
        emptyCallbackPolls.removeAll()
        previousCallbackCounts.removeAll()
    }

    func reconcile(snapshot: AudioDiscoverySnapshot) {
        if snapshot.serviceGeneration != latestSnapshot.serviceGeneration { prepareForRecovery() }
        latestSnapshot = snapshot
        let activeIDs = Set(snapshot.activeProcesses.map(\.processID))
        attemptedProcessIDs.formIntersection(activeIDs)

        for processID in Set(controls.keys).union(sessions.keys).subtracting(activeIDs) {
            stop(processID: processID)
            states.removeValue(forKey: processID)
            controls.removeValue(forKey: processID)
            identities.removeValue(forKey: processID)
        }

        for process in snapshot.activeProcesses {
            restoreControls(for: process)
            if isIgnored(process) { stop(processID: process.processID) }
        }

        reconcileRoutes(for: snapshot.activeProcesses, outputDevices: snapshot.outputDevices)

        for process in snapshot.activeProcesses
        where process.isProducingAudio && !isIgnored(process) && !attemptedProcessIDs.contains(process.processID) {
            start(process: process, outputDevices: snapshot.outputDevices)
        }
    }

    private func isIgnored(_ process: AudioProcess) -> Bool {
        guard let key = ApplicationAudioPreferences.identity(for: process) else { return false }
        return preferences.entries[key]?.isIgnored == true
    }

    func state(for processID: pid_t) -> AudioCaptureState {
        states[processID] ?? .idle
    }

    func isManaging(_ processID: pid_t) -> Bool {
        sessions[processID] != nil
    }

    func controls(for processID: pid_t) -> ApplicationAudioControls {
        controls[processID] ?? ApplicationAudioControls()
    }

    func setGain(_ gain: Double, for processID: pid_t) {
        var value = controls(for: processID)
        guard gain.isFinite else { return }
        value.gain = min(max(gain, 0), 1)
        saveAndApply(value, for: processID)
    }

    func setBoost(_ boost: Int, for processID: pid_t) {
        var value = controls(for: processID)
        value.boost = min(4, max(1, boost))
        saveAndApply(value, for: processID)
    }
    func setEqualizerEnabled(_ enabled: Bool, for processID: pid_t) {
        var value = controls(for: processID)
        value.equalizerEnabled = enabled
        saveAndApply(value, for: processID)
    }
    func setEqualizer(_ bands: [Double], for processID: pid_t) {
        guard bands.count == 10, bands.allSatisfy({ $0.isFinite && abs($0) <= 12 }) else { return }
        var value = controls(for: processID)
        value.equalizer = bands
        saveAndApply(value, for: processID)
    }

    func toggleMute(for processID: pid_t) {
        var value = controls(for: processID)
        value.isMuted.toggle()
        saveAndApply(value, for: processID)
    }

    func setRoutePreference(_ preference: AudioRoutePreference, for process: AudioProcess) {
        if case let .device(uid) = preference,
           !latestSnapshot.outputDevices.contains(where: { $0.id == uid }) {
            states[process.processID] = .failed(.invalidSelection)
            return
        }

        var value = controls(for: process.processID)
        let resolvedUID = AudioRouteResolver.outputDevice(
            for: preference,
            in: latestSnapshot.outputDevices
        )?.id
        guard value.routePreference != preference || value.activeOutputDeviceUID != resolvedUID else { return }
        value.routePreference = preference
        saveAndApply(value, for: process.processID)
        reconcileRoutes(for: latestSnapshot.activeProcesses, outputDevices: latestSnapshot.outputDevices)
        if sessions[process.processID] == nil && process.isProducingAudio {
            attemptedProcessIDs.remove(process.processID)
            start(process: process, outputDevices: latestSnapshot.outputDevices)
        }
    }

    private func reconcileRoutes(
        for processes: [AudioProcess],
        outputDevices: [AudioOutputDevice]
    ) {
        for process in processes where !isIgnored(process) {
            let processID = process.processID
            let value = controls(for: processID)
            let resolvedDevices = AudioRouteResolver.outputDevices(for: value.routePreference, in: outputDevices)
            let resolvedDevice = resolvedDevices.first

            if sessions[processID] != nil {
                guard resolvedDevices.map(\.id) != value.activeOutputDeviceUIDs else { continue }
                stop(processID: processID)
                attemptedProcessIDs.remove(processID)
                start(process: process, outputDevices: outputDevices)
            } else if case .failed(.invalidSelection) = state(for: processID), resolvedDevice != nil {
                attemptedProcessIDs.remove(processID)
            }
        }
    }

    private func stop(processID: pid_t, failure: AudioCaptureFailure? = nil) {
        guard let session = sessions.removeValue(forKey: processID) else {
            if let failure { states[processID] = .failed(failure) }
            return
        }
        states[processID] = .stopping
        session.stop()
        emptyCallbackPolls.removeValue(forKey: processID)
        previousCallbackCounts.removeValue(forKey: processID)
        states[processID] = failure.map(AudioCaptureState.failed) ?? .idle
        if sessions.isEmpty {
            statisticsTimer?.invalidate()
            statisticsTimer = nil
        }
    }

    private func applyControls(for processID: pid_t) {
        guard let session = sessions[processID] else { return }
        let value = controls(for: processID)
        session.setGain(value.effectiveGain, muted: value.isMuted)
        session.setEqualizer(value.effectiveEqualizer)
        session.setOutputVolumes(preferences.softwareVolumes)
    }

    private func startStatisticsTimerIfNeeded() {
        guard statisticsTimer == nil else { return }
        statisticsTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.updateStatistics() }
        }
    }

    private func updateStatistics() {
        var failedProcessIDs: [pid_t] = []
        for (processID, session) in sessions {
            let statistics = session.statistics()
            let isProducing = latestSnapshot.activeProcesses.first { $0.processID == processID }?.isProducingAudio == true
            let previousCount = previousCallbackCounts[processID] ?? 0
            previousCallbackCounts[processID] = statistics.callbackCount
            if statistics.callbackCount == previousCount && isProducing {
                let pollCount = emptyCallbackPolls[processID, default: 0] + 1
                emptyCallbackPolls[processID] = pollCount
                if pollCount >= 6 {
                    failedProcessIDs.append(processID)
                    continue
                }
            } else {
                emptyCallbackPolls[processID] = 0
            }
            states[processID] = .running(statistics)
        }
        for processID in failedProcessIDs {
            stop(processID: processID, failure: .noAudioReceived)
        }
    }
}
