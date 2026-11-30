import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session = WakeSession()
    private var item: NSStatusItem!
    private lazy var panel = TimerPanel()
    private let logs = FlameIcon.image(frame: nil)
    private let flames = (0..<FlameIcon.frameCount).map { FlameIcon.image(frame: $0) }
    private var animation: Timer?
    private var frame = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(clicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        panel.onStart = { [weak self] duration in
            guard let self else { return false }
            do { try self.session.start(for: duration); return true }
            catch { self.showError(error); return false }
        }
        session.onChange = { [weak self] in self?.refresh() }
        session.onError = { [weak self] in self?.showError($0) }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(refresh), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        refresh()
    }

    @objc private func woke() { session.expireIfDue() }

    @objc private func clicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            menu.autoenablesItems = false
            menu.addItem(withTitle: stateDescription, action: nil, keyEquivalent: "").isEnabled = false
            menu.addItem(.separator())
            menu.addItem(withTitle: "타이머 설정…", action: #selector(showTimer), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: "불씨 종료", action: #selector(quit), keyEquivalent: "").target = self
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY - 2), in: button)
        } else {
            do { try session.toggle() } catch { showError(error) }
        }
    }

    private var stateDescription: String {
        if let deadline = session.deadline {
            let formatter = DateFormatter()
            formatter.locale = .current
            formatter.timeStyle = .short
            formatter.dateStyle = Calendar.current.isDateInToday(deadline) ? .none : .short
            return "\(formatter.string(from: deadline))에 꺼짐"
        }
        return session.isOn ? "켜짐 · 직접 끌 때까지" : "꺼짐"
    }

    @objc private func refresh() {
        guard let button = item?.button else { return }
        animation?.invalidate()
        animation = nil
        frame = 0
        button.image = session.isOn ? flames[0] : logs
        button.toolTip = "불씨 · \(stateDescription)\n클릭: 켜기/끄기 · 우클릭: 타이머"
        button.setAccessibilityLabel("불씨 · \(stateDescription)")
        guard session.isOn, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let timer = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.frame = (self.frame + 1) % self.flames.count
            self.item.button?.image = self.flames[self.frame]
        }
        timer.tolerance = 0.025
        RunLoop.main.add(timer, forMode: .common)
        animation = timer
    }

    @objc private func showTimer() {
        if let button = item.button { panel.show(below: button) }
    }
    @objc private func quit() { NSApp.terminate(nil) }
    private func showError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "불씨"
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
    func applicationWillTerminate(_ notification: Notification) {
        animation?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        session.onChange = nil
        try? session.stop()
    }
}
