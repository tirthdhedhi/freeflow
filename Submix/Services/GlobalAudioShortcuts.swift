import AppKit
import Carbon
import Combine
import Foundation

@MainActor
final class GlobalAudioShortcuts: ObservableObject {
    static let shared = GlobalAudioShortcuts()
    static let actions = ["Volume Up", "Volume Down", "Mute App", "Toggle Panel"]
    static let keys: [(String, UInt32)] = [("Disabled", UInt32.max), ("F13", 105), ("F14", 107), ("F15", 113), ("F16", 106), ("Up", 126), ("Down", 125), ("M", 46), ("Space", 49)]
    @Published private(set) var status: String?
    @Published private(set) var codes: [UInt32] = [UInt32.max, UInt32.max, UInt32.max, UInt32.max]
    @Published private(set) var modifiers: [UInt32] = Array(repeating: UInt32(controlKey | optionKey), count: 4)
    var perform: ((Int) -> Void)?
    private var references: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private let signature: OSType = 0x46465257

    private init() {
        if let saved = UserDefaults.standard.array(forKey: "globalShortcutCodes") as? [UInt32], saved.count == 4 {
            codes = saved
        }
    }

    func configure() {
        if let saved = UserDefaults.standard.array(forKey: "globalShortcutModifiers") as? [UInt32], saved.count == 4 { modifiers = saved }
        if handler == nil {
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                guard let event else { return OSStatus(eventNotHandledErr) }
                var identifier = EventHotKeyID()
                let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                               MemoryLayout<EventHotKeyID>.size, nil, &identifier)
                guard status == noErr else { return status }
                MainActor.assumeIsolated {
                    GlobalAudioShortcuts.shared.perform?(Int(identifier.id) - 1)
                }
                return noErr
            }, 1, &type, nil, &handler)
            guard result == noErr else { status = "Could not install shortcuts (\(result))."; return }
        }
        for reference in references { UnregisterEventHotKey(reference) }
        references.removeAll()
        status = nil
        for index in codes.indices where codes[index] != UInt32.max {
            var reference: EventHotKeyRef?
            let result = RegisterEventHotKey(codes[index], modifiers[index],
                                             EventHotKeyID(signature: signature, id: UInt32(index + 1)),
                                             GetApplicationEventTarget(), 0, &reference)
            if result == noErr, let reference { references.append(reference) }
            else { status = "Shortcut for \(Self.actions[index]) could not register (\(result)); choose another key." }
        }
    }

    func record(_ event: NSEvent, action: Int) {
        let flags = event.modifierFlags
        var value: UInt32 = 0
        if flags.contains(.command) { value |= UInt32(cmdKey) }
        if flags.contains(.control) { value |= UInt32(controlKey) }
        if flags.contains(.option) { value |= UInt32(optionKey) }
        if flags.contains(.shift) { value |= UInt32(shiftKey) }
        guard value & UInt32(cmdKey | controlKey | optionKey) != 0 else {
            status = "Include Command, Control, or Option in your shortcut."
            return
        }
        guard !codes.indices.contains(where: { $0 != action && codes[$0] == UInt32(event.keyCode) && modifiers[$0] == value }) else {
            status = "This shortcut is already assigned."
            return
        }
        modifiers[action] = value
        codes[action] = UInt32(event.keyCode)
        UserDefaults.standard.set(modifiers, forKey: "globalShortcutModifiers")
        UserDefaults.standard.set(codes, forKey: "globalShortcutCodes")
        var names = UserDefaults.standard.stringArray(forKey: "globalShortcutLabels") ?? Array(repeating: "", count: 4)
        names[action] = (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "") + (flags.contains(.shift) ? "⇧" : "") + (flags.contains(.command) ? "⌘" : "") + (event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)")
        UserDefaults.standard.set(names, forKey: "globalShortcutLabels")
        configure()
    }
    func label(for index: Int) -> String {
        guard codes[index] != UInt32.max else { return "Record Shortcut" }
        if let labels = UserDefaults.standard.stringArray(forKey: "globalShortcutLabels"), labels.indices.contains(index), !labels[index].isEmpty { return labels[index] }
        return "⌃⌥" + (Self.keys.first { $0.1 == codes[index] }?.0 ?? "Key \(codes[index])")
    }
    func setKey(_ key: UInt32, action: Int) {
        guard codes.indices.contains(action) else { return }
        if key != UInt32.max, let duplicate = codes.indices.first(where: { $0 != action && codes[$0] == key }) {
            status = "This shortcut is already used by \(Self.actions[duplicate])."
            return
        }
        codes[action] = key
        UserDefaults.standard.set(codes, forKey: "globalShortcutCodes")
        configure()
    }
}

@MainActor
final class SubmixMediaKeys: ObservableObject {
    static let shared = SubmixMediaKeys()
    @Published private(set) var active = false
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    func configure() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil; source = nil; active = false
        guard UserDefaults.standard.bool(forKey: "mediaKeysEnabled"), AXIsProcessTrusted() else { return }
        let mask = CGEventMask(1 << 14) // NX_SYSDEFINED: hardware media keys.
        guard let created = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, _ in
            let consumed = MainActor.assumeIsolated {
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = SubmixMediaKeys.shared.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return false
                }
                guard let key = NSEvent(cgEvent: event), key.subtype.rawValue == 8 else { return false }
                let code = (key.data1 >> 16) & 0xffff
                guard [0, 1, 7].contains(code) else { return false }
                if ((key.data1 >> 8) & 0xff) == 0x0a {
                    GlobalAudioShortcuts.shared.perform?(code == 0 ? 0 : code == 1 ? 1 : 2)
                }
                return true
            }
            return consumed ? nil : Unmanaged.passUnretained(event)
        }, userInfo: nil) else { return }
        tap = created
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        CGEvent.tapEnable(tap: created, enable: true)
        active = true
    }
}
