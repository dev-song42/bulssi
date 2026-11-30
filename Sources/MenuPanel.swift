import AppKit

extension NSPanel {
    func present(below button: NSStatusBarButton) {
        if let host = button.window, let screen = host.screen {
            let anchor = host.convertToScreen(button.convert(button.bounds, to: nil))
            let bounds = screen.visibleFrame
            let left = min(max(anchor.midX - frame.width / 2, bounds.minX + 6),
                           bounds.maxX - frame.width - 6)
            setFrameTopLeftPoint(NSPoint(x: left, y: min(anchor.minY - 3, bounds.maxY)))
        } else { center() }
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }
}
