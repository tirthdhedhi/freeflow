import Foundation
import Testing
@testable import FreeFlow

@MainActor
struct ApplicationAudioPreferencesTests {
    private func process(pid: Int32, bundle: String? = "test.player", url: URL? = nil) -> AudioProcess {
        AudioProcess(id: "pid:\(pid)", audioObjectID: UInt32(pid), processID: pid,
                     bundleIdentifier: bundle, name: "Player", applicationURL: url, isProducingAudio: false)
    }

    private func isolatedDefaults() -> (UserDefaults, String) {
        let name = "dev.tirthdhedhi.freeflow.tests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: name)!, name)
    }

    @Test func restoresControlsAcrossStoreAndProcessRelaunch() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ApplicationAudioPreferences(defaults: defaults)
        let first = AudioCaptureStore(preferences: preferences)
        first.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [process(pid: 11)]))
        first.setGain(0.34, for: 11)
        first.toggleMute(for: 11)
        let second = AudioCaptureStore(preferences: ApplicationAudioPreferences(defaults: defaults))
        second.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [process(pid: 22)]))
        #expect(second.controls(for: 22).gain == 0.34)
        #expect(second.controls(for: 22).isMuted)
        #expect(second.controls(for: 22).activeOutputDeviceUID == nil)
        #expect(!second.isManaging(22))
    }

    @Test func preferredUIDSurvivesFallbackAndSystemDefaultStaysDynamic() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ApplicationAudioPreferences(defaults: defaults)
        var controls = ApplicationAudioControls(gain: 0.4, isMuted: true, routePreference: .device(uid: "airpods"))
        controls.activeOutputDeviceUID = "speakers"
        preferences.save(controls, for: "bundle:player")
        let restored = ApplicationAudioPreferences(defaults: defaults).controls(for: "bundle:player")
        #expect(restored.routePreference == .device(uid: "airpods"))
        #expect(restored.activeOutputDeviceUID == nil)
        controls.routePreference = .systemDefault
        preferences.save(controls, for: "bundle:player")
        #expect(ApplicationAudioPreferences(defaults: defaults).controls(for: "bundle:player").routePreference == .systemDefault)
    }

    @Test func routeChoiceRestoresForPausedAppWithoutStartingCapture() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ApplicationAudioPreferences(defaults: defaults)
        let app = process(pid: 11)
        let airpods = AudioOutputDevice(id: "airpods", name: "AirPods", transport: .bluetooth,
                                       channelCount: 2, nominalSampleRate: 48000, isDefault: false)
        let speakers = AudioOutputDevice(id: "speakers", name: "Speakers", transport: .builtIn,
                                        channelCount: 2, nominalSampleRate: 48000, isDefault: true)
        let capture = AudioCaptureStore(preferences: preferences)
        capture.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [airpods, speakers], activeProcesses: [app]))
        capture.setRoutePreference(.device(uid: "airpods"), for: app)
        #expect(!capture.isManaging(11))
        let restored = AudioCaptureStore(preferences: ApplicationAudioPreferences(defaults: defaults))
        restored.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [speakers], activeProcesses: [process(pid: 22)]))
        let choice = restored.controls(for: 22).routePreference
        #expect(choice == .device(uid: "airpods"))
        #expect(AudioRouteResolver.outputDevice(for: choice, in: [speakers])?.id == "speakers")
        #expect(AudioRouteResolver.outputDevice(for: choice, in: [speakers, airpods])?.id == "airpods")
        #expect(!restored.isManaging(22))
    }

    @Test func identityUsesOwnerBundleAndNeverPID() {
        let owner = Bundle.main.bundleURL
        #expect(ApplicationAudioPreferences.identity(for: process(pid: 1, bundle: "helper.one", url: owner)) ==
                ApplicationAudioPreferences.identity(for: process(pid: 2, bundle: "helper.two", url: owner)))
        #expect(ApplicationAudioPreferences.identity(for: process(pid: 1)) ==
                ApplicationAudioPreferences.identity(for: process(pid: 99)))
        #expect(ApplicationAudioPreferences.identity(for: process(pid: 1, bundle: nil)) == nil)
    }

    @Test func corruptAndFutureVersionsAreSafe() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("broken".utf8), forKey: ApplicationAudioPreferences.storageKey)
        let corrupt = ApplicationAudioPreferences(defaults: defaults)
        #expect(corrupt.statusMessage != nil)
        #expect(corrupt.controls(for: "bundle:player").gain == 1)
        let future = Data(#"{"version":999,"newSchema":true}"#.utf8)
        defaults.set(future, forKey: ApplicationAudioPreferences.storageKey)
        let newer = ApplicationAudioPreferences(defaults: defaults)
        newer.save(ApplicationAudioControls(gain: 0.1), for: "bundle:player")
        #expect(defaults.data(forKey: ApplicationAudioPreferences.storageKey) == future)
        newer.reset()
        newer.save(ApplicationAudioControls(gain: 0.1), for: "bundle:player")
        #expect(ApplicationAudioPreferences(defaults: defaults).controls(for: "bundle:player").gain == 0.1)
    }

    @Test func resetUpdatesLiveControlsAndClearsDisk() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ApplicationAudioPreferences(defaults: defaults)
        let capture = AudioCaptureStore(preferences: preferences)
        capture.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [process(pid: 11)]))
        capture.setGain(0.2, for: 11)
        capture.toggleMute(for: 11)
        preferences.reset()
        #expect(capture.controls(for: 11) == ApplicationAudioControls())
        #expect(defaults.data(forKey: ApplicationAudioPreferences.storageKey) == nil)
    }

    @Test func sameAppHelpersShareChangesButOtherAppsStayIndependent() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let capture = AudioCaptureStore(preferences: ApplicationAudioPreferences(defaults: defaults))
        capture.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [
            process(pid: 11), process(pid: 22), process(pid: 33, bundle: "other.player")
        ]))
        capture.setGain(0.2, for: 11)
        #expect(capture.controls(for: 22).gain == 0.2)
        #expect(capture.controls(for: 33).gain == 1)
        capture.reconcile(snapshot: .empty)
        capture.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [process(pid: 11, bundle: "other.player")]))
        #expect(capture.controls(for: 11).gain == 1)
    }
}
