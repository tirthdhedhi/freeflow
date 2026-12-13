import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSWindowDelegate {
    private let statusItem: NSStatusItem
    private let panel: MenuBarPanel
    private var globalMouseMonitor: Any?
    private var localEventMonitor: Any?

    init(discoveryStore: AudioDiscoveryStore) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        let hostingView = NSHostingView(rootView: MenuBarContentView(discoveryStore: discoveryStore))
        hostingView.sizingOptions = [.intrinsicContentSize]
        let contentSize = hostingView.fittingSize

        panel = MenuBarPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()
        configureStatusItem()
        configurePanel(hostingView: hostingView, contentSize: contentSize)
    }

    func shutdown() {
        dismissPanel()
        panel.delegate = nil
        statusItem.button?.target = nil
        removeEventMonitors()
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "waveform.circle.fill", accessibilityDescription: "FreeFlow")
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(togglePanel)
        button.sendAction(on: [.leftMouseUp])
    }

    private func configurePanel(hostingView: NSHostingView<MenuBarContentView>, contentSize: NSSize) {
        panel.contentView = hostingView
        panel.setContentSize(contentSize)
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.hasShadow = true
        panel.backgroundColor = .windowBackgroundColor
    }

    @objc private func togglePanel() {
        panel.isVisible ? dismissPanel() : presentPanel()
    }

    private func presentPanel() {
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        panel.setFrameOrigin(
            PanelPositioning.origin(
                panelSize: panel.frame.size,
                visibleScreenFrame: screen.visibleFrame,
                topInset: 8
            )
        )
        panel.makeKeyAndOrderFront(nil)
        installEventMonitors()
    }

    private func dismissPanel() {
        panel.orderOut(nil)
        removeEventMonitors()
    }

    private func installEventMonitors() {
        removeEventMonitors()
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.dismissPanel()
            }
        }
        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown, event.keyCode == 53 {
                dismissPanel()
                return nil
            }
            if event.window !== panel, event.window !== statusItem.button?.window {
                dismissPanel()
            }
            return event
        }
    }

    private func removeEventMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
    }

    func windowWillClose(_ notification: Notification) {
        removeEventMonitors()
    }
}

private final class MenuBarPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        orderOut(sender)
    }
}
