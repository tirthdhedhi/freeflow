import AppKit
import SwiftUI

@main
struct UIRenderer {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        if CommandLine.arguments.contains("--interactive") {
            app.setActivationPolicy(.accessory)
            app.finishLaunching()
            let window = NSWindow(contentRect: NSRect(x: 150, y: 150, width: 840, height: 650), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.title = "Submix Settings Preview"
            window.contentView = NSHostingView(rootView: SettingsView().environment(\.colorScheme, .dark))
            window.appearance = NSAppearance(named: .darkAqua)
            window.orderBack(nil)
            app.run()
            return
        }
        app.setActivationPolicy(.prohibited)
        app.finishLaunching()
        let directory = URL(fileURLWithPath: "/tmp/submix-ui-renders", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        func render<V: View>(_ view: V, name: String, width: CGFloat, height: CGFloat, dark: Bool = true) throws {
            let hosting = NSHostingView(rootView: view.environment(\.colorScheme, dark ? .dark : .light).environment(\.controlActiveState, .active))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.contentView = hosting
            hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { fatalError("No bitmap") }
            hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name + ".png"))
            window.close()
        }
        let fixtureOutputs = [
            AudioOutputDevice(id: "layout-speakers", name: "MacBook Pro Speakers", transport: .builtIn, channelCount: 2, nominalSampleRate: 48000, isDefault: true),
            AudioOutputDevice(id: "layout-airpods", name: "AirPods Pro", transport: .bluetooth, channelCount: 2, nominalSampleRate: 48000, isDefault: false),
            AudioOutputDevice(id: "layout-display", name: "Studio Display", transport: .displayPort, channelCount: 2, nominalSampleRate: 48000, isDefault: false),
            AudioOutputDevice(id: "layout-loopback", name: "Loopback 2ch", transport: .virtual, channelCount: 2, nominalSampleRate: 48000, isDefault: false)]
        let fixtureApps = ["Spotify", "Arc", "Logic Pro", "Google Meet"].enumerated().map { index, name in
            AudioProcess(id: "layout-\(index)", audioObjectID: UInt32(index + 1), processID: Int32(index + 100), bundleIdentifier: "layout.\(index)", name: name, applicationURL: nil, isProducingAudio: false)
        }
        let fixture = AudioDiscoverySnapshot(outputDevices: fixtureOutputs, activeProcesses: fixtureApps)
        let fixtureService = MixerLayoutDiscovery(snapshot: fixture)
        let fixtureDiscovery = AudioDiscoveryStore(service: fixtureService)
        fixtureDiscovery.start()
        let fixtureDefaults = UserDefaults(suiteName: "dev.submix.layout.\(UUID().uuidString)")!
        let fixtureCapture = AudioCaptureStore(preferences: ApplicationAudioPreferences(defaults: fixtureDefaults))
        fixtureCapture.reconcile(snapshot: fixture)
        for (index, level) in [0.68, 0.42, 0.81, 0.56].enumerated() { fixtureCapture.setGain(level, for: Int32(index + 100)) }
        try render(MenuBarContentView(discoveryStore: fixtureDiscovery, captureStore: fixtureCapture), name: "compact-mixer", width: 468, height: 564)
        for page in SettingsPage.allCases {
            try render(SettingsView(initialPage: page), name: "settings-\(page.id)", width: 840, height: 650)
        }
        let devices = [AudioOutputDevice(id: "preview-speakers", name: "MacBook Pro Speakers", transport: .builtIn, channelCount: 2, nominalSampleRate: 48000, isDefault: true),
                       AudioOutputDevice(id: "preview-airpods", name: "AirPods Pro", transport: .bluetooth, channelCount: 2, nominalSampleRate: 48000, isDefault: false)]
        let process = AudioProcess(id: "preview", audioObjectID: 0, processID: 0, bundleIdentifier: "preview.player", name: "Spotify", applicationURL: URL(fileURLWithPath: "/Applications/Spotify.app"), isProducingAudio: true)
        let states: [(String, AudioCaptureState, Bool, Bool)] = [
            ("playing", .running(AudioCaptureStatistics(callbackCount: 10, frameCount: 2560, sampleRate: 48000, channelCount: 2, peak: 0.6)), false, true),
            ("paused", .idle, false, false),
            ("ignored", .idle, true, true),
            ("denied", .failed(.permissionDenied), false, true),
            ("unsupported", .failed(.unsupportedFormat), false, true),
            ("stalled", .failed(.noAudioReceived), false, true)]
        for (name, state, ignored, producing) in states {
            let view = AudioApplicationRow(application: process, isProducingAudio: producing, isIgnored: ignored, isCaptured: true,
                captureState: state, gain: 0.75, isMuted: false, outputDevices: devices, routePreference: .device(uid: "preview-airpods"),
                activeOutputDeviceUID: "preview-airpods", setGain: { _ in }, toggleMute: {}, setRoutePreference: { _ in })
                .padding(16).frame(width: 380).background(SubmixColor.panelBackground)
            try render(view, name: "app-\(name)", width: 380, height: name == "denied" || name == "unsupported" || name == "stalled" ? 350 : 230)
        }
        try render(AudioRoutingPopover(name: "Spotify", preference: .device(uid: "preview-airpods"), devices: devices, multiple: false, apply: { _ in }, cancel: {}), name: "routing-single", width: 360, height: 360)
        try render(AudioRoutingPopover(name: "Spotify", preference: .devices(uids: ["preview-speakers", "preview-airpods"]), devices: devices, multiple: true, apply: { _ in }, cancel: {}), name: "routing-multiple", width: 360, height: 440)
        try render(DeviceInspectorView(device: devices[1], control: DeviceVolumeControl(uid: devices[1].id), dismiss: {}), name: "device-inspector", width: 530, height: 660)
        try render(DeviceSettingsPane(devices: devices), name: "devices", width: 580, height: 620)
        try render(SettingsView(initialPage: .general), name: "settings-general-light", width: 840, height: 650, dark: false)
        print(directory.path)
    }
}

@MainActor
private final class MixerLayoutDiscovery: AudioDiscoveryProviding {
    var onChange: ((AudioDiscoverySnapshot) -> Void)?
    let snapshot: AudioDiscoverySnapshot
    init(snapshot: AudioDiscoverySnapshot) { self.snapshot = snapshot }
    func start() throws { onChange?(snapshot) }
    func refresh() throws { onChange?(snapshot) }
    func stop() {}
}
