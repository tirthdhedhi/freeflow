import CoreAudio
import Foundation

@MainActor
final class AudioCaptureStore: ObservableObject {
    @Published private(set) var state = AudioCaptureState.idle
    @Published private(set) var selectedProcessID: pid_t?
    @Published private(set) var controls: [pid_t: ApplicationAudioControls] = [:]

    private let session = ProcessTapCaptureSession()
    private var statisticsTimer: Timer?
    private var attemptedProcessIDs = Set<pid_t>()
    private var emptyCallbackPolls = 0
    private var latestSnapshot = AudioDiscoverySnapshot.empty

    func start(process: AudioProcess, outputDevices: [AudioOutputDevice]) {
        guard selectedProcessID != process.processID else { return }
        if selectedProcessID != nil { stop() }
        attemptedProcessIDs.insert(process.processID)

        let preferredUID = controls(for: process.processID).outputDeviceUID
        guard let outputDevice = outputDevices.first(where: { $0.id == preferredUID })
            ?? outputDevices.first(where: \.isDefault)
            ?? outputDevices.first
        else {
            state = .failed(.invalidSelection)
            return
        }

        var control = controls(for: process.processID)
        control.outputDeviceUID = outputDevice.id
        controls[process.processID] = control

        state = .preparing
        do {
            try session.start(selection: AudioCaptureSelection(
                processObjectID: process.audioObjectID,
                processID: process.processID,
                outputDeviceUID: outputDevice.id
            ))
            selectedProcessID = process.processID
            applyControls(for: process.processID)
            state = .running(session.statistics())
            emptyCallbackPolls = 0
            startStatisticsTimer()
        } catch let failure as AudioCaptureFailure {
            selectedProcessID = nil
            state = .failed(failure)
        } catch {
            selectedProcessID = nil
            state = .failed(.coreAudio(operation: "Start capture", status: kAudioHardwareUnspecifiedError))
        }
    }

    func stop() {
        statisticsTimer?.invalidate()
        statisticsTimer = nil
        emptyCallbackPolls = 0
        guard selectedProcessID != nil else {
            state = .idle
            return
        }
        state = .stopping
        session.stop()
        selectedProcessID = nil
        state = .idle
    }

    func reconcile(snapshot: AudioDiscoverySnapshot) {
        latestSnapshot = snapshot
        let activeIDs = Set(snapshot.activeProcesses.map(\.processID))
        attemptedProcessIDs.formIntersection(activeIDs)

        if let selectedProcessID, !activeIDs.contains(selectedProcessID) {
            stop()
        }

        guard selectedProcessID == nil,
              let process = snapshot.activeProcesses.first(where: {
                  !attemptedProcessIDs.contains($0.processID)
              })
        else { return }
        start(process: process, outputDevices: snapshot.outputDevices)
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
            state = .failed(.invalidSelection)
            return
        }

        var value = controls(for: process.processID)
        guard value.outputDeviceUID != deviceUID else { return }
        value.outputDeviceUID = deviceUID
        controls[process.processID] = value

        if selectedProcessID != nil { stop() }
        attemptedProcessIDs.remove(process.processID)
        start(process: process, outputDevices: latestSnapshot.outputDevices)
    }

    private func applyControls(for processID: pid_t) {
        guard selectedProcessID == processID else { return }
        let value = controls(for: processID)
        session.setGain(value.gain, muted: value.isMuted)
    }

    private func startStatisticsTimer() {
        statisticsTimer?.invalidate()
        statisticsTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, selectedProcessID != nil else { return }
                let statistics = session.statistics()
                if statistics.callbackCount == 0 {
                    emptyCallbackPolls += 1
                    if emptyCallbackPolls >= 6 {
                        session.stop()
                        selectedProcessID = nil
                        statisticsTimer?.invalidate()
                        statisticsTimer = nil
                        state = .failed(.noAudioReceived)
                        return
                    }
                } else {
                    emptyCallbackPolls = 0
                }
                state = .running(statistics)
            }
        }
    }
}
