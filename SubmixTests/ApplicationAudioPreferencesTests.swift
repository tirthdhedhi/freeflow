import Foundation
import Testing
@testable import Submix

@MainActor
struct ApplicationAudioPreferencesTests {
    private func process(pid: Int32, bundle: String? = "test.player", url: URL? = nil) -> AudioProcess {
        AudioProcess(id: "pid:\(pid)", audioObjectID: UInt32(pid), processID: pid,
                     bundleIdentifier: bundle, name: "Player", applicationURL: url, isProducingAudio: false)
    }

    private func isolatedDefaults() -> (UserDefaults, String) {
        let name = "dev.tirthdhedhi.submix.tests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: name)!, name)
    }

    @Test func hiddenAppPersistsWithoutChangingAudioIntent() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = ApplicationAudioPreferences(defaults: defaults)
        let key = "bundle:test.player"
        let value = ApplicationAudioControls(gain: 0.4, isMuted: true, routePreference: .device(uid: "speakers"))
        prefs.save(value, for: key)
        prefs.setApplicationHidden(true, identity: key)
        let restored = ApplicationAudioPreferences(defaults: defaults)
        #expect(restored.hiddenApplications.contains(key))
        #expect(restored.controls(for: key) == value)
        #expect(restored.entries[key]?.isIgnored != true)
        restored.setApplicationHidden(false, identity: key)
        #expect(!ApplicationAudioPreferences(defaults: defaults).hiddenApplications.contains(key))
        restored.setApplicationHidden(true, identity: key)
        restored.reset()
        #expect(restored.hiddenApplications.isEmpty)
    }

    @Test func permissionStateDoesNotTreatUnverifiedAsVerified() {
        let status = CaptureStatus()
        status.update([:])
        #expect(status.state == .unverified)
        status.update([1: .running(AudioCaptureStatistics(callbackCount: 0, frameCount: 0, sampleRate: 48000, channelCount: 2))])
        #expect(status.state == .unverified)
        status.update([1: .running(AudioCaptureStatistics(callbackCount: 10, frameCount: 2560, sampleRate: 48000, channelCount: 2))])
        #expect(status.state == .verified)
        status.update([1: .failed(.permissionDenied)])
        #expect(status.state == .denied)
    }

    @Test func profileSelectionReturnsToCustomAfterEditing() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = ApplicationAudioPreferences(defaults: defaults)
        prefs.save(ApplicationAudioControls(gain: 0.4), for: "bundle:player")
        prefs.saveProfile(named: "Work")
        #expect(prefs.activeProfileName == "Work")
        prefs.save(ApplicationAudioControls(gain: 0.5), for: "bundle:player")
        #expect(prefs.activeProfileName == nil)
        prefs.applyProfile(named: "Work")
        #expect(prefs.activeProfileName == "Work")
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
    @Test func managementProfilesAndDevicePreferencesPersist() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = ApplicationAudioPreferences(defaults: defaults)
        let app = process(pid: 11)
        prefs.remember(app)
        let key = ApplicationAudioPreferences.identity(for: app)!
        prefs.setPinned(true, for: key)
        prefs.setIgnored(true, for: key)
        prefs.save(ApplicationAudioControls(gain: 0.25, routePreference: .devices(uids: ["a", "b"])), for: key)
        prefs.saveProfile(named: "Work")
        prefs.save(ApplicationAudioControls(gain: 0.75), for: key)
        prefs.applyProfile(named: "Work")
        prefs.setDeviceHidden(true, uid: "a")
        prefs.setDeviceFavorite(true, uid: "b")
        prefs.setSoftwareVolume(0.4, uid: "b")
        let restored = ApplicationAudioPreferences(defaults: defaults)
        #expect(restored.controls(for: key).gain == 0.25)
        #expect(restored.controls(for: key).routePreference == .devices(uids: ["a", "b"]))
        #expect(restored.entries[key]?.isPinned == true)
        #expect(restored.entries[key]?.isIgnored == true)
        #expect(restored.hiddenDevices.contains("a"))
        #expect(restored.favoriteDevices.contains("b"))
        #expect(restored.softwareVolumes["b"] == 0.4)
        #expect(restored.forcedSoftwareUIDs.contains("b"))
        restored.useSoftwareVolume(false, uid: "b")
        #expect(ApplicationAudioPreferences(defaults: defaults).softwareVolumes["b"] == nil)
        restored.deleteProfile(named: "Work")
        #expect(ApplicationAudioPreferences(defaults: defaults).profiles.isEmpty)
    }

    @Test func versionOneMigratesWithoutLosingRouteIntent() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data(#"{"version":1,"applications":{"bundle:test.player":{"gain":0.3,"isMuted":true,"preferredDeviceUID":"airpods"}}}"#.utf8), forKey: ApplicationAudioPreferences.storageKey)
        let prefs = ApplicationAudioPreferences(defaults: defaults)
        #expect(prefs.controls(for: "bundle:test.player").routePreference == .device(uid: "airpods"))
        #expect(prefs.controls(for: "bundle:test.player").isMuted)
        prefs.remember(process(pid: 11))
        #expect(ApplicationAudioPreferences(defaults: defaults).controls(for: "bundle:test.player").gain == 0.3)
    }

    @Test func ignoredAppNeverStartsTapAndCanBeReenabledWhilePaused() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = ApplicationAudioPreferences(defaults: defaults)
        let app = process(pid: 11)
        prefs.remember(app)
        let key = ApplicationAudioPreferences.identity(for: app)!
        prefs.setIgnored(true, for: key)
        let capture = AudioCaptureStore(preferences: prefs)
        capture.start(process: app, outputDevices: [])
        #expect(capture.state(for: 11) == .idle)
        capture.reconcile(snapshot: AudioDiscoverySnapshot(outputDevices: [], activeProcesses: [app]))
        prefs.setIgnored(false, for: key)
        #expect(!capture.isManaging(11))
        capture.prepareForRecovery()
        #expect(!capture.isManaging(11))
    }

}
