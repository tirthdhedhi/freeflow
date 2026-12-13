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

    func applicationDidFinishLaunching(_ notification: Notification) {
        let discoveryStore = AudioDiscoveryStore()
        self.discoveryStore = discoveryStore
        menuBarController = MenuBarController(discoveryStore: discoveryStore)
        discoveryStore.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        discoveryStore?.stop()
        menuBarController?.shutdown()
        menuBarController = nil
        discoveryStore = nil
    }
}

