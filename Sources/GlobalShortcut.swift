import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    let keyCode: UInt16
    let modifiers: UInt32
    let keyName: String

    private static let modifierKeys: [(NSEvent.ModifierFlags, Int, String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"),
        (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")
    ]

    init?(keyCode: UInt16, flags: NSEvent.ModifierFlags, keyName: String) {
        guard !flags.intersection([.command, .control, .option]).isEmpty, !keyName.isEmpty else { return nil }
        self.keyCode = keyCode
        self.keyName = keyName
        modifiers = Self.modifierKeys.reduce(0) { value, key in
            flags.contains(key.0) ? value | UInt32(key.1) : value
        }
    }

    var title: String {
        Self.modifierKeys.filter { modifiers & UInt32($0.1) != 0 }.map { $0.2 }.joined() + keyName
    }
}

enum ShortcutError: LocalizedError {
    case unavailable, registration
    var errorDescription: String? {
        switch self {
        case .unavailable: return "이미 사용 중인 단축키예요. 다른 조합을 눌러 주세요."
        case .registration: return "이 조합을 등록할 수 없어요. 다른 조합을 눌러 주세요."
        }
    }
}

final class GlobalShortcut {
    private static let signature: OSType = 0x42554C53 // BULS
    private static let preference = "toggleShortcut"
    private let defaults: UserDefaults
    private var handler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?
    private var active: Shortcut?
    private var identifier: UInt32 = 0
    private var held = false
    var onPress: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        var types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
            return owner.receive(event)
        }, types.count, &types, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    private func receive(_ event: EventRef) -> OSStatus {
        var id = EventHotKeyID()
        guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                  EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
              id.signature == Self.signature, id.id == identifier, hotKey != nil else {
            return OSStatus(eventNotHandledErr)
        }
        let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
        let shouldToggle = pressed && !held
        held = pressed
        if shouldToggle { onPress?() }
        return noErr
    }

    var saved: Shortcut? {
        guard let data = defaults.data(forKey: Self.preference) else { return nil }
        return try? PropertyListDecoder().decode(Shortcut.self, from: data)
    }

    func restore() throws {
        if let saved { try set(saved) }
    }

    func set(_ shortcut: Shortcut?) throws {
        if let current = active, let shortcut,
           current.keyCode == shortcut.keyCode && current.modifiers == shortcut.modifiers { return }
        let nextID = identifier &+ 1
        let encoded = try shortcut.map { try PropertyListEncoder().encode($0) }
        var replacement: EventHotKeyRef?
        if let shortcut {
            guard handler != nil else { throw ShortcutError.registration }
            let status = RegisterEventHotKey(UInt32(shortcut.keyCode), shortcut.modifiers,
                EventHotKeyID(signature: Self.signature, id: nextID), GetApplicationEventTarget(),
                OptionBits(kEventHotKeyExclusive), &replacement)
            guard status == noErr else {
                throw status == eventHotKeyExistsErr ? ShortcutError.unavailable : ShortcutError.registration
            }
        }
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = replacement
        identifier = nextID
        active = shortcut
        held = false
        if let encoded {
            defaults.set(encoded, forKey: Self.preference)
        } else { defaults.removeObject(forKey: Self.preference) }
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
