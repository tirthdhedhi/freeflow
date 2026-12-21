import AppKit
import Combine
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSWindowDelegate {
    private let statusItem: NSStatusItem
    private let panel: MenuBarPanel
    private let discoveryStore: AudioDiscoveryStore
    private var globalMouseMonitor: Any?
    private var localEventMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    init(discoveryStore: AudioDiscoveryStore, captureStore: AudioCaptureStore) {
        self.discoveryStore = discoveryStore
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        let hostingView = NSHostingView(rootView: MenuBarContentView(
            discoveryStore: discoveryStore,
            captureStore: captureStore
        ))
        hostingView.sizingOptions = []
        let contentSize = NSSize(
            width: FreeFlowPanelMetrics.width,
            height: PanelSizing.idealHeight(deviceCount: 0, applicationCount: 0)
        )

        panel = MenuBarPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()
        configureStatusItem()
        configurePanel(hostingView: hostingView, contentSize: contentSize)
        observeDiscoveryContent()
    }

    func shutdown() {
        dismissPanel()
        panel.delegate = nil
        statusItem.button?.target = nil
        removeEventMonitors()
        cancellables.removeAll()
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        let icon = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            for lane in 0..<3 {
                let y = CGFloat(4 + lane * 5)
                let path = NSBezierPath()
                path.move(to: NSPoint(x: 2, y: y))
                path.curve(to: NSPoint(x: 18, y: y), controlPoint1: NSPoint(x: 7, y: y + 4), controlPoint2: NSPoint(x: 13, y: y - 4))
                path.lineWidth = 1.5
                path.lineCapStyle = .round
                path.stroke()
            }
            return true
        }
        icon.isTemplate = true
        icon.accessibilityDescription = "FreeFlow"
        button.image = icon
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

    @objc func togglePanel() {
        panel.isVisible ? dismissPanel() : presentPanel()
    }

    private func presentPanel() {
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        resizePanel(for: screen)
        panel.setFrameOrigin(
            PanelPositioning.origin(
                panelSize: panel.frame.size,
                visibleScreenFrame: screen.visibleFrame,
                topInset: FreeFlowPanelMetrics.topInset
            )
        )
        panel.makeKeyAndOrderFront(nil)
        installEventMonitors()
    }

    private func observeDiscoveryContent() {
        discoveryStore.$snapshot
            .combineLatest(discoveryStore.$state)
            .combineLatest(ApplicationAudioPreferences.shared.$entries)
            .sink { [weak self] _, _ in
                guard let self, panel.isVisible,
                      let screen = statusItem.button?.window?.screen ?? panel.screen ?? NSScreen.main
                else { return }
                resizePanel(for: screen)
                panel.setFrameOrigin(
                    PanelPositioning.origin(
                        panelSize: panel.frame.size,
                        visibleScreenFrame: screen.visibleFrame,
                        topInset: FreeFlowPanelMetrics.topInset
                    )
                )
            }
            .store(in: &cancellables)
    }

    private func resizePanel(for screen: NSScreen) {
        let height = PanelSizing.constrainedHeight(
            deviceCount: discoveryStore.snapshot.outputDevices.count,
            applicationCount: discoveryStore.snapshot.activeProcesses.count + inactivePinnedCount,
            availableScreenHeight: screen.visibleFrame.height,
            screenMargin: FreeFlowPanelMetrics.screenMargin
        )
        panel.setContentSize(NSSize(width: FreeFlowPanelMetrics.width, height: height))
    }

    private var inactivePinnedCount: Int {
        let active = Set(discoveryStore.snapshot.activeProcesses.compactMap(ApplicationAudioPreferences.identity(for:)))
        return ApplicationAudioPreferences.shared.entries.filter { $0.value.isPinned == true && !active.contains($0.key) }.count
    }

    private func ownsWindow(_ window: NSWindow?) -> Bool {
        var current = window
        while let candidate = current {
            if candidate === panel { return true }
            current = candidate.parent
        }
        return false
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
                guard let self, self.panel.attachedSheet == nil else { return }
                self.dismissPanel()
            }
        }
        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if panel.attachedSheet != nil { return event }
            if event.type == .keyDown, event.keyCode == 53, event.window === panel, panel.childWindows?.isEmpty != false {
                dismissPanel()
                return nil
            }
            if event.type != .keyDown, !ownsWindow(event.window), event.window !== statusItem.button?.window {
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
