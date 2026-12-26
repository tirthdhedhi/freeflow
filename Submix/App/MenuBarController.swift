import AppKit
import Combine
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSWindowDelegate {
    private let statusItem: NSStatusItem
    private var measuredHeight: CGFloat?
    private let panel: MenuBarPanel
    private let discoveryStore: AudioDiscoveryStore
    private var globalMouseMonitor: Any?
    private var localEventMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    init(discoveryStore: AudioDiscoveryStore, captureStore: AudioCaptureStore) {
        self.discoveryStore = discoveryStore
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let hostingView = NSHostingView(rootView: MenuBarContentView(
            discoveryStore: discoveryStore,
            captureStore: captureStore
        ))
        hostingView.sizingOptions = []
        let contentSize = NSSize(
            width: SubmixPanelMetrics.width,
            height: PanelSizing.idealHeight(deviceCount: 0, applicationCount: 0)
        )

        panel = MenuBarPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()
        if UserDefaults.standard.integer(forKey: "submixLogoRevision") < 1 {
            UserDefaults.standard.set("submix", forKey: "menuBarSymbol")
            UserDefaults.standard.set(1, forKey: "submixLogoRevision")
        }
        configureStatusItem()
        hostingView.rootView = MenuBarContentView(discoveryStore: discoveryStore, captureStore: captureStore,
            availableHeight: (NSScreen.main?.visibleFrame.height ?? 900) - 16,
            onContentHeightChange: { [weak self] height in
                guard let self, height.isFinite, height > 0 else { return }
                self.measuredHeight = ceil(height)
                if self.panel.isVisible, let screen = self.panel.screen ?? NSScreen.main {
                    self.resizePanel(for: screen)
                    self.panel.setFrameOrigin(PanelPositioning.origin(panelSize: self.panel.frame.size, visibleScreenFrame: screen.visibleFrame, topInset: SubmixPanelMetrics.topInset))
                }
            })
        configurePanel(hostingView: hostingView, contentSize: contentSize)
        observeDiscoveryContent()
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.updateStatusSymbol() }
        }.store(in: &cancellables)
        if CommandLine.arguments.contains("--status-diagnostics") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self else { return }
                let report = "visible=\(self.statusItem.isVisible) length=\(self.statusItem.length) policy=\(NSApp.activationPolicy().rawValue) button=\(String(describing: self.statusItem.button?.frame)) window=\(String(describing: self.statusItem.button?.window?.frame)) windowVisible=\(String(describing: self.statusItem.button?.window?.isVisible)) screens=\(NSScreen.screens.map { ($0.localizedName, $0.frame) })"
                try? report.write(toFile: "/tmp/submix-status-diagnostics.txt", atomically: true, encoding: .utf8)
            }
        }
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
        statusItem.autosaveName = "Submix.MenuBar"
        statusItem.isVisible = true
        updateStatusSymbol()
        button.toolTip = "Submix — application audio controls"
        button.setAccessibilityLabel("Submix")
        button.target = self
        button.action = #selector(togglePanel)
        button.sendAction(on: [.leftMouseUp])
    }

    private func updateStatusSymbol() {
        let symbol = UserDefaults.standard.string(forKey: "menuBarSymbol") ?? "submix"
        statusItem.button?.title = ""
        if symbol == "submix" {
            statusItem.button?.image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
                NSColor.labelColor.setStroke()
                NSColor.labelColor.setFill()
                for (index, y) in [11.0, 6.0, 10.0].enumerated() {
                    let x = 4.0 + Double(index) * 5.0
                    let path = NSBezierPath()
                    path.move(to: NSPoint(x: x, y: 3)); path.line(to: NSPoint(x: x, y: 15))
                    path.lineWidth = 1.3; path.lineCapStyle = .round; path.stroke()
                    NSBezierPath(roundedRect: NSRect(x: x - 2.1, y: y - 1.4, width: 4.2, height: 2.8), xRadius: 0.8, yRadius: 0.8).fill()
                }
                return true
            }
        } else {
            statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Submix")
        }
        statusItem.button?.image?.isTemplate = true
        statusItem.button?.imagePosition = .imageOnly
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

    func showPanel() { presentPanel(on: NSScreen.main) }

    private func presentPanel(on requestedScreen: NSScreen? = nil) {
        guard let screen = requestedScreen ?? statusItem.button?.window?.screen ?? NSScreen.main else { return }
        resizePanel(for: screen)
        panel.setFrameOrigin(
            PanelPositioning.origin(
                panelSize: panel.frame.size,
                visibleScreenFrame: screen.visibleFrame,
                topInset: SubmixPanelMetrics.topInset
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
                        topInset: SubmixPanelMetrics.topInset
                    )
                )
            }
            .store(in: &cancellables)
    }

    private func resizePanel(for screen: NSScreen) {
        if let host = panel.contentView as? NSHostingView<MenuBarContentView>, host.rootView.availableHeight != screen.visibleFrame.height - 16 {
            host.rootView.availableHeight = screen.visibleFrame.height - 16
        }
        let fallbackHeight = PanelSizing.constrainedHeight(
            deviceCount: discoveryStore.snapshot.outputDevices.count,
            applicationCount: discoveryStore.snapshot.activeProcesses.count + inactivePinnedCount,
            availableScreenHeight: screen.visibleFrame.height,
            screenMargin: SubmixPanelMetrics.screenMargin
        )
        let height = min(measuredHeight ?? fallbackHeight, screen.visibleFrame.height - 16)
        panel.setContentSize(NSSize(width: SubmixPanelMetrics.width, height: height))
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
