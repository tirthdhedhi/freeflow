import CoreAudio
import Foundation

@MainActor
final class AudioCaptureStore: ObservableObject {
    @Published private(set) var states: [pid_t: AudioCaptureState] = [:]
    @Published private(set) var controls: [pid_t: ApplicationAudioControls] = [:]

    private var sessions: [pid_t: ProcessTapCaptureSession] = [:]
    private var statisticsTimer: Timer?
    private var attemptedProcessIDs = Set<pid_t>()
    private var emptyCallbackPolls: [pid_t: Int] = [:]
    private var latestSnapshot = AudioDiscoverySnapshot.empty

    func start(process: AudioProcess, outputDevices: [AudioOutputDevice]) {
        guard sessions[process.processID] == nil else { return }
        attemptedProcessIDs.insert(process.processID)

        let preferredUID = controls(for: process.processID).outputDeviceUID
        guard let outputDevice = outputDevices.first(where: { $0.id == preferredUID })
            ?? outputDevices.first(where: \.isDefault)
            ?? outputDevices.first
        else {
            states[process.processID] = .failed(.invalidSelection)
            return
        }

        var control = controls(for: process.processID)
        control.outputDeviceUID = outputDevice.id
        controls[process.processID] = control
        states[process.processID] = .preparing

        let session = ProcessTapCaptureSession()
        do {
            try session.start(selection: AudioCaptureSelection(
                processObjectID: process.audioObjectID,
                processID: process.processID,
                outputDeviceUID: outputDevice.id
            ))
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
    }

    func reconcile(snapshot: AudioDiscoverySnapshot) {
        latestSnapshot = snapshot
        let activeIDs = Set(snapshot.activeProcesses.map(\.processID))
        attemptedProcessIDs.formIntersection(activeIDs)

        for processID in Set(sessions.keys).subtracting(activeIDs) {
            stop(processID: processID)
            states.removeValue(forKey: processID)
            controls.removeValue(forKey: processID)
        }

        for process in snapshot.activeProcesses where !attemptedProcessIDs.contains(process.processID) {
            start(process: process, outputDevices: snapshot.outputDevices)
        }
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
        value.gain = min(max(gain, 0), 1)
        controls[processID] = value
        applyControls(for: processID)
    }

    func toggleMute(for processID: pid_t) {
        var value = controls(for: processID)
        value.isMuted.toggle()
        controls[processID] = value
        applyControls(for: processID)
    }

    func setOutputDevice(_ deviceUID: String, for process: AudioProcess) {
        guard latestSnapshot.outputDevices.contains(where: { $0.id == deviceUID }) else {
            states[process.processID] = .failed(.invalidSelection)
            return
        }

        var value = controls(for: process.processID)
        guard value.outputDeviceUID != deviceUID else { return }
        value.outputDeviceUID = deviceUID
        controls[process.processID] = value

        stop(processID: process.processID)
        attemptedProcessIDs.remove(process.processID)
        start(process: process, outputDevices: latestSnapshot.outputDevices)
    }

    private func stop(processID: pid_t, failure: AudioCaptureFailure? = nil) {
        guard let session = sessions.removeValue(forKey: processID) else {
            if let failure { states[processID] = .failed(failure) }
            return
        }
        states[processID] = .stopping
        session.stop()
        emptyCallbackPolls.removeValue(forKey: processID)
        states[processID] = failure.map(AudioCaptureState.failed) ?? .idle
        if sessions.isEmpty {
            statisticsTimer?.invalidate()
            statisticsTimer = nil
        }
    }

    private func applyControls(for processID: pid_t) {
        guard let session = sessions[processID] else { return }
        let value = controls(for: processID)
        session.setGain(value.gain, muted: value.isMuted)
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
            if statistics.callbackCount == 0 {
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
