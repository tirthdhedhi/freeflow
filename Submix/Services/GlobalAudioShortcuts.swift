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
            let result = RegisterEventHotKey(codes[index], UInt32(controlKey | optionKey),
                                             EventHotKeyID(signature: signature, id: UInt32(index + 1)),
                                             GetApplicationEventTarget(), 0, &reference)
            if result == noErr, let reference { references.append(reference) }
            else { status = "Shortcut for \(Self.actions[index]) could not register (\(result)); choose another key." }
        }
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
