import AppKit
import Carbon

_ = NSApplication.shared
let suite = "bulssi.shortcut.tests." + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }

func chord(_ code: Int, _ modifiers: NSEvent.ModifierFlags, _ label: String) -> Shortcut? {
    Shortcut(keyCode: UInt16(code), flags: modifiers, keyName: label)
}

precondition(chord(kVK_ANSI_B, [], "B") == nil)
precondition(chord(kVK_ANSI_B, [.shift], "B") == nil)
let first = chord(kVK_ANSI_B, [.control, .option, .command], "B")!
let second = chord(kVK_ANSI_J, [.control, .option, .command], "J")!
precondition(first.title == "⌃⌥⌘B")

do {
    let keys = GlobalShortcut(defaults: defaults)
    precondition(keys.saved == nil)
    try keys.set(first)
    try keys.set(first)
    var occupied: EventHotKeyRef?
    let result = RegisterEventHotKey(UInt32(second.keyCode), second.modifiers,
        EventHotKeyID(signature: 0x54455354, id: 1), GetApplicationEventTarget(),
        OptionBits(kEventHotKeyExclusive), &occupied)
    precondition(result == noErr)
    do {
        try keys.set(second)
        fatalError("An occupied key replaced the working shortcut")
    } catch { precondition(keys.saved == first) }
    UnregisterEventHotKey(occupied)
    try keys.set(second)
}
let restored = GlobalShortcut(defaults: defaults)
try restored.restore()
precondition(restored.saved == second)
try restored.set(nil)
precondition(GlobalShortcut(defaults: defaults).saved == nil)
print("PASS: validation, register, conflict, replace, restore, remove")
