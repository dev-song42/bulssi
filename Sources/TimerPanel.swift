import AppKit

final class TimerPanel: NSPanel, NSTextFieldDelegate {
    private let hours = NSTextField(string: "0")
    private let minutes = NSTextField(string: "30")
    private let start = NSButton(title: "시작", target: nil, action: nil)
    var onStart: ((TimeInterval) -> Bool)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 300, height: 136),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "불씨 타이머"
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .floating
        guard let content = contentView else { return }
        let prompt = NSTextField(labelWithString: "얼마 뒤에 불씨를 끌까요?")
        prompt.font = .systemFont(ofSize: 14, weight: .semibold)
        prompt.frame = NSRect(x: 20, y: 99, width: 260, height: 20)
        content.addSubview(prompt)
        for (field, unit, x) in [(hours, "시간", 20), (minutes, "분", 158)] {
            field.frame = NSRect(x: x, y: 57, width: 74, height: 25)
            field.alignment = .right
            field.delegate = self
            field.setAccessibilityLabel(unit)
            content.addSubview(field)
            let label = NSTextField(labelWithString: unit)
            label.frame = NSRect(x: x + 82, y: 59, width: 40, height: 20)
            content.addSubview(label)
        }
        let cancel = NSButton(title: "취소", target: self, action: #selector(dismiss))
        cancel.keyEquivalent = "\u{1b}"
        cancel.frame = NSRect(x: 131, y: 12, width: 75, height: 32)
        content.addSubview(cancel)
        start.frame = NSRect(x: 207, y: 12, width: 78, height: 32)
        start.target = self
        start.action = #selector(submit)
        start.keyEquivalent = "\r"
        content.addSubview(start)
        initialFirstResponder = minutes
        hours.nextKeyView = minutes
        minutes.nextKeyView = start
    }

    func show(below button: NSStatusBarButton) {
        if let host = button.window, let screen = host.screen {
            let anchor = host.convertToScreen(button.convert(button.bounds, to: nil))
            let bounds = screen.visibleFrame
            let left = min(max(anchor.midX - frame.width / 2, bounds.minX + 6),
                           bounds.maxX - frame.width - 6)
            setFrameTopLeftPoint(NSPoint(x: left, y: min(anchor.minY - 3, bounds.maxY)))
        } else { center() }
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        minutes.selectText(nil)
    }

    func controlTextDidChange(_ notification: Notification) {
        start.isEnabled = tryDuration(hours.stringValue, minutes.stringValue) != nil
    }

    @objc private func submit() {
        guard let duration = tryDuration(hours.stringValue, minutes.stringValue) else { return }
        if onStart?(duration) == true { close() }
    }

    @objc private func dismiss() { close() }
}
