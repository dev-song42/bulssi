import AppKit

final class TimerPanel: NSPanel, NSTextFieldDelegate {
    private let hours = NSTextField(string: "0")
    private let minutes = NSTextField(string: "30")
    private let start = NSButton(title: "시작", target: nil, action: nil)
    var onStart: ((TimeInterval) -> Bool)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 227, height: 157),
                   styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        title = "불씨 타이머"
        backgroundColor = NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
                return NSColor(srgbRed: 0.19, green: 0.16, blue: 0.14, alpha: 1)
            }
            return NSColor(srgbRed: 1.0, green: 0.95, blue: 0.90, alpha: 1)
        }
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        level = .floating
        guard let content = contentView else { return }

        for (field, unit, x) in [(hours, "시간", 19), (minutes, "분", 119)] {
            let label = NSTextField(labelWithString: unit)
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            label.textColor = .secondaryLabelColor
            label.frame = NSRect(x: x, y: 92, width: 89, height: 17)
            content.addSubview(label)

            field.font = .monospacedDigitSystemFont(ofSize: 17, weight: .regular)
            field.alignment = .right
            field.placeholderString = "0"
            field.frame = NSRect(x: x, y: 60, width: 89, height: 28)
            field.delegate = self
            field.setAccessibilityLabel(unit)
            content.addSubview(field)
        }

        let cancel = NSButton(title: "취소", target: self, action: #selector(dismiss))
        cancel.keyEquivalent = "\u{1b}"
        cancel.frame = NSRect(x: 78, y: 12, width: 65, height: 32)
        content.addSubview(cancel)
        start.target = self
        start.action = #selector(submit)
        start.keyEquivalent = "\r"
        start.frame = NSRect(x: 143, y: 12, width: 70, height: 32)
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
