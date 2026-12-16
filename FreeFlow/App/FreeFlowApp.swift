import AppKit
import SwiftUI

@main
struct FreeFlowApp: App {
    @NSApplicationDelegateAdaptor(FreeFlowApplicationDelegate.self) private var applicationDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class FreeFlowApplicationDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var discoveryStore: AudioDiscoveryStore?
    private var captureStore: AudioCaptureStore?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let discoveryStore = AudioDiscoveryStore()
        let captureStore = AudioCaptureStore()
        self.discoveryStore = discoveryStore
        self.captureStore = captureStore
        menuBarController = MenuBarController(discoveryStore: discoveryStore, captureStore: captureStore)
        discoveryStore.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        discoveryStore?.stop()
        captureStore?.stop()
        menuBarController?.shutdown()
        menuBarController = nil
        discoveryStore = nil
        captureStore = nil
    }
}

