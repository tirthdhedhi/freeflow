import AppKit
import Combine
import SwiftUI

@main
struct SubmixApp: App {
    @NSApplicationDelegateAdaptor(SubmixApplicationDelegate.self) private var applicationDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class SubmixApplicationDelegate: NSObject, NSApplicationDelegate {
    private var subscriptions = Set<AnyCancellable>()
    private var menuBarController: MenuBarController?
    private var discoveryStore: AudioDiscoveryStore?
    private var captureStore: AudioCaptureStore?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let discoveryStore = AudioDiscoveryStore()
        let captureStore = AudioCaptureStore()
        self.discoveryStore = discoveryStore
        self.captureStore = captureStore
        menuBarController = MenuBarController(discoveryStore: discoveryStore, captureStore: captureStore)
        captureStore.$states.sink { CaptureStatus.shared.update($0) }.store(in: &subscriptions)
        discoveryStore.$snapshot.sink { [weak captureStore] snapshot in
            captureStore?.reconcile(snapshot: snapshot)
        }.store(in: &subscriptions)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.discoveryStore?.stop()
                    self?.captureStore?.stop()
                }
            }.store(in: &subscriptions)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.captureStore?.prepareForRecovery()
                    self?.discoveryStore?.start()
                }
            }.store(in: &subscriptions)
        GlobalAudioShortcuts.shared.perform = { [weak self] action in self?.handleShortcut(action) }
        GlobalAudioShortcuts.shared.configure()
        SubmixMediaKeys.shared.configure()
        discoveryStore.start()
        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.async { [weak self] in self?.menuBarController?.showPanel() }
        }
    }

    private func handleShortcut(_ action: Int) {
        if action == 3 { menuBarController?.togglePanel(); return }
        guard let snapshot = discoveryStore?.snapshot, let captureStore else { return }
        let frontApp = NSWorkspace.shared.frontmostApplication
        let frontPID = frontApp?.processIdentifier
        let frontIdentity = frontApp?.bundleIdentifier.map { "bundle:\($0)" }
        let candidates = snapshot.activeProcesses.filter {
            ApplicationAudioPreferences.identity(for: $0).flatMap { ApplicationAudioPreferences.shared.entries[$0]?.isIgnored } != true
        }
        let target = candidates.first {
            $0.isProducingAudio && ($0.processID == frontPID || ApplicationAudioPreferences.identity(for: $0) == frontIdentity)
        } ?? candidates.first { $0.isProducingAudio }
            ?? candidates.first { $0.processID == frontPID || ApplicationAudioPreferences.identity(for: $0) == frontIdentity }
        guard let target else { return }
        let current = captureStore.controls(for: target.processID)
        let step = UserDefaults.standard.double(forKey: "shortcutVolumeStep")
        let amount = step > 0 && step <= 0.25 ? step : 0.05
        VolumeFeedbackHUD.shared.show(name: target.name, gain: action == 2 ? current.gain : min(1, max(0, current.gain + (action == 0 ? amount : -amount))), muted: action == 2 ? !current.isMuted : false)
        if action == 2 { captureStore.toggleMute(for: target.processID) }
        else {
            if action == 0 && current.isMuted { captureStore.toggleMute(for: target.processID) }
            captureStore.setGain(current.gain + (action == 0 ? amount : -amount), for: target.processID)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard let command = AudioAutomationCommand(url: url) else { continue }
            if command.action == "profile", let name = command.value {
                ApplicationAudioPreferences.shared.applyProfile(named: name)
                continue
            }
            guard let identity = command.applicationIdentity else { continue }
            let preferences = ApplicationAudioPreferences.shared
            var controls = preferences.controls(for: identity)
            switch command.action {
            case "volume":
                guard let value = command.value.flatMap(Double.init), value.isFinite, (0...1).contains(value) else { continue }
                controls.gain = value
            case "mute":
                guard let value = command.value, ["true", "false"].contains(value) else { continue }
                controls.isMuted = value == "true"
            case "route":
                guard let value = command.value, !value.isEmpty else { continue }
                controls.routePreference = value == "default" ? .systemDefault : .device(uid: value)
            default: continue
            }
            preferences.edit(controls, for: identity)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        menuBarController?.showPanel()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        subscriptions.removeAll()
        discoveryStore?.stop()
        captureStore?.stop()
        menuBarController?.shutdown()
        menuBarController = nil
        discoveryStore = nil
        captureStore = nil
    }
}


@MainActor
final class VolumeFeedbackHUD {
    static let shared = VolumeFeedbackHUD()
    private var panel: NSPanel?
    private var dismiss: DispatchWorkItem?
    func show(name: String, gain: Double, muted: Bool) {
        dismiss?.cancel()
        if panel == nil {
            let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 88), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.level = .floating; panel.isOpaque = false; panel.backgroundColor = .clear
            panel.ignoresMouseEvents = true; panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            self.panel = panel
        }
        panel?.contentView = NSHostingView(rootView: VStack(spacing: 8) {
            HStack { Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill"); Text(name).lineLimit(1); Spacer(); Text("\(Int(gain * 100))%") }
            ProgressView(value: muted ? 0 : min(1, gain)).tint(Color(red: 0.54, green: 0.65, blue: 1))
        }.font(.system(size: 12)).padding(16).frame(width: 240, height: 88).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16)))
        if let screen = NSScreen.main { panel?.setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - 120, y: screen.visibleFrame.minY + 70)) }
        panel?.orderFrontRegardless()
        let work = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
        dismiss = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3, execute: work)
    }
}
