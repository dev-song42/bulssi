import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session = WakeSession()
    private var item: NSStatusItem!
    private lazy var panel = TimerPanel()
    private let shortcuts = GlobalShortcut()
    private lazy var shortcutPanel = ShortcutPanel(shortcuts: shortcuts)
    private var shortcutError: String?
    private let logs = FlameIcon.image(frame: nil)
    private let flames = (0..<FlameIcon.frameCount).map { FlameIcon.image(frame: $0) }
    private var displayedFlames: [NSImage] = []
    private var countdownTick: Timer?
    private let animator = FlameAnimator(frameCount: FlameIcon.frameCount)
    private var screensAsleep = false
    private var screenLocked = false
    private static let screenLockedName = Notification.Name("com.apple.screenIsLocked")
    private static let screenUnlockedName = Notification.Name("com.apple.screenIsUnlocked")

    private(set) lazy var statusMenu: NSMenu = {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(withTitle: stateDescription, action: #selector(toggle), keyEquivalent: "").target = self
        menu.addItem(.separator())
        let display = menu.addItem(withTitle: "화면도 켜두기", action: #selector(toggleDisplay(_:)), keyEquivalent: "")
        display.target = self
        display.state = session.keepsDisplayAwake ? .on : .off
        menu.addItem(withTitle: "타이머 설정…", action: #selector(showTimer), keyEquivalent: "").target = self
        menu.addItem(withTitle: "단축키 설정…", action: #selector(showShortcuts), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "불씨 종료", action: #selector(quit), keyEquivalent: "").target = self
        return menu
    }()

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
        shortcuts.onPress = { [weak self] in
            guard let self else { return }
            if self.shortcutPanel.isKeyWindow { self.shortcutPanel.selectCurrent() }
            else { self.toggle() }
        }
        do { try shortcuts.restore() }
        catch { shortcutError = error.localizedDescription }
        session.onChange = { [weak self] in self?.refresh() }
        session.onError = { [weak self] in self?.showError($0) }
        animator.onFrame = { [weak self] in
            guard let self else { return }
            self.item.button?.image = self.displayedFlames[$0]
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(refresh), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(self, selector: #selector(screenChanged(_:)), name: name, object: nil)
        }
        for name in [Self.screenLockedName, Self.screenUnlockedName] {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(screenChanged(_:)), name: name, object: nil)
        }
        refresh()
    }

    @objc private func woke() {
        session.expireIfDue()
        refresh()
    }

    /// Nobody sees the menu bar while the screens sleep or the session is locked, so the flame rests;
    /// it plays again briefly when the screen comes back.
    @objc private func screenChanged(_ note: Notification) {
        switch note.name {
        case NSWorkspace.screensDidSleepNotification: screensAsleep = true
        case NSWorkspace.screensDidWakeNotification: screensAsleep = false
        case Self.screenLockedName: screenLocked = true
        default: screenLocked = false
        }
        let hidden = screensAsleep || screenLocked
        guard hidden != animator.isHidden else { return }
        animator.isHidden = hidden
        if !hidden { refresh() }
    }

    @objc private func clicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            statusMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY - 2), in: button)
        } else {
            toggle()
        }
    }

    @objc private func toggle() {
        do { try session.toggle() } catch { showError(error) }
    }

    @objc private func toggleDisplay(_ sender: NSMenuItem) {
        do {
            try session.setKeepsDisplayAwake(!session.keepsDisplayAwake)
            sender.state = session.keepsDisplayAwake ? .on : .off
        } catch { showError(error) }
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
        animator.stop()
        statusMenu.items[0].title = session.deadline == nil ? stateDescription : "켜짐 · \(stateDescription)"
        updateCountdown()
        button.toolTip = "불씨 · \(stateDescription)\n클릭: 켜기/끄기 · 우클릭: 메뉴"
        button.setAccessibilityLabel("불씨 · \(stateDescription)")
        guard session.isOn, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        animator.play()
    }

    private func updateCountdown() {
        countdownTick?.invalidate()
        countdownTick = nil
        guard let deadline = session.deadline else {
            displayedFlames = flames
            item.length = NSStatusItem.squareLength
            item.button?.image = session.isOn ? flames[animator.frame] : logs
            return
        }

        let minutes = max(0, Int(ceil(deadline.timeIntervalSinceNow / 60)))
        let label = FlameIcon.countdownText(minutes: minutes)
        displayedFlames = flames.map { FlameIcon.withCountdown($0, label: label) }
        let image = displayedFlames[animator.frame]
        item.length = image.size.width + 12
        item.button?.image = image
        guard minutes > 0 else { return }

        let nextChange = deadline.addingTimeInterval(-Double(minutes - 1) * 60)
        let timer = Timer(fire: nextChange, interval: 0, repeats: false) { [weak self] _ in
            self?.updateCountdown()
        }
        countdownTick = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    @objc private func showShortcuts() {
        if let button = item.button {
            shortcutPanel.show(below: button, error: shortcutError)
            shortcutError = nil
        }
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
        animator.stop()
        countdownTick?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
        session.onChange = nil
        try? session.stop()
    }
}
