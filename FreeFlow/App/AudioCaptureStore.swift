import CoreAudio
import Foundation

@MainActor
final class AudioCaptureStore: ObservableObject {
    @Published private(set) var state = AudioCaptureState.idle
    @Published private(set) var selectedProcessID: pid_t?

    private let session = ProcessTapCaptureSession()
    private var statisticsTimer: Timer?

    func toggle(process: AudioProcess, outputDevices: [AudioOutputDevice]) {
        if selectedProcessID == process.processID {
            stop()
            return
        }

        if selectedProcessID != nil {
            stop()
        }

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

    func reconcile(activeProcesses: [AudioProcess]) {
        guard let selectedProcessID,
              !activeProcesses.contains(where: { $0.processID == selectedProcessID })
        else { return }
        stop()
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
