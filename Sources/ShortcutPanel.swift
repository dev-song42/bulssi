import AppKit
import Carbon

final class ShortcutPanel: NSPanel {
    private let shortcuts: GlobalShortcut
    private let preview = NSTextField(labelWithString: "")
    private let hint = NSTextField(wrappingLabelWithString: "")
    private let save = NSButton(title: "저장", target: nil, action: nil)
    private let clear = NSButton(title: "해제", target: nil, action: nil)
    private var pending: Shortcut?
    private let instructions = "⌘, ⌃ 또는 ⌥를 포함한 키 조합을 눌러 주세요."

    init(shortcuts: GlobalShortcut) {
        self.shortcuts = shortcuts
        super.init(contentRect: NSRect(x: 0, y: 0, width: 294, height: 145),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "단축키 설정"
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .floating
        guard let content = contentView else { return }
        preview.alignment = .center
        preview.font = .systemFont(ofSize: 20, weight: .medium)
        preview.frame = NSRect(x: 12, y: 93, width: 270, height: 32)
        content.addSubview(preview)
        hint.alignment = .center
        hint.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 12, y: 48, width: 270, height: 40)
        content.addSubview(hint)
        let cancel = NSButton(title: "취소", target: self, action: #selector(dismiss))
        cancel.keyEquivalent = "\u{1b}"
        clear.target = self
        clear.action = #selector(removeShortcut)
        save.target = self
        save.action = #selector(submit)
        save.keyEquivalent = "\r"
        for (button, x) in [(clear, 10), (cancel, 150), (save, 215)] {
            button.frame = NSRect(x: x, y: 10, width: 67, height: 30)
            content.addSubview(button)
        }
    }

    func show(below button: NSStatusBarButton, error: String?) {
        pending = shortcuts.saved
        preview.stringValue = pending?.title ?? "단축키 없음"
        hint.stringValue = error ?? instructions
        clear.isEnabled = pending != nil
        save.isEnabled = false
        present(below: button)
    }

    // An already registered combination arrives via Carbon instead of keyDown.
    func selectCurrent() {
        if let shortcut = shortcuts.saved { select(shortcut) }
    }

    private func select(_ shortcut: Shortcut) {
        pending = shortcut
        preview.stringValue = shortcut.title
        hint.stringValue = "이 조합으로 불씨를 켜거나 끕니다."
        save.isEnabled = true
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        capture(event) || super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        if !capture(event) { super.sendEvent(event) }
    }

    private func capture(_ event: NSEvent) -> Bool {
        guard isKeyWindow, event.type == .keyDown else { return false }
        let flags = event.modifierFlags.intersection([.control, .command, .shift, .option])
        let code = Int(event.keyCode)
        if flags.isEmpty && [kVK_Escape, kVK_Return, kVK_ANSI_KeypadEnter, kVK_Tab, kVK_Space].contains(code) {
            return false
        }
        if flags == [.shift] && code == kVK_Tab { return false }
        if event.isARepeat { return true }
        let special = [kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌤", kVK_Tab: "⇥",
                       kVK_Space: "Space", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
                       kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→",
                       kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖",
                       kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟"]
        let text = event.characters(byApplyingModifiers: []) ?? ""
        let keyName: String
        if let label = special[code] { keyName = label }
        else if let scalar = text.unicodeScalars.first, (0xF704...0xF726).contains(scalar.value) {
            keyName = "F" + String(scalar.value - 0xF704 + 1)
        } else if text.count == 1 && text.rangeOfCharacter(from: .controlCharacters) == nil {
            keyName = text.uppercased()
        } else { keyName = "" }

        if let shortcut = Shortcut(keyCode: event.keyCode, flags: flags, keyName: keyName) {
            select(shortcut)
        } else { hint.stringValue = instructions }
        return true
    }

    @objc private func dismiss() { close() }
    @objc private func submit() { apply(pending) }
    @objc private func removeShortcut() { apply(nil) }

    private func apply(_ shortcut: Shortcut?) {
        do {
            try shortcuts.set(shortcut)
            close()
        } catch { hint.stringValue = error.localizedDescription }
    }
}
