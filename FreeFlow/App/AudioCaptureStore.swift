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

    func start(process: AudioProcess, outputDevices: [AudioOutputDevice]) {
        guard selectedProcessID != process.processID else { return }
        if selectedProcessID != nil { stop() }
        attemptedProcessIDs.insert(process.processID)

        guard let outputDevice = outputDevices.first(where: \.isDefault) ?? outputDevices.first else {
            state = .failed(.invalidSelection)
            return
        }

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
                state = .running(session.statistics())
            }
        }
    }
}
