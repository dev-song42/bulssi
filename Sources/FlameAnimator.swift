import Foundation

/// Plays the flame for a few whole cycles, then rests on the first frame so the menu bar stays idle.
final class FlameAnimator {
    private let frameCount: Int
    private let interval: TimeInterval
    private let cycles: Int
    private var timer: Timer?
    private var remainingFrames = 0
    private(set) var frame = 0
    var onFrame: ((Int) -> Void)?
    var isRunning: Bool { timer != nil }
    /// True while the screens sleep or the session is locked: nobody can see the menu bar.
    var isHidden = false { didSet { if isHidden { stop() } } }

    init(frameCount: Int, interval: TimeInterval = 0.12, cycles: Int = 2) {
        self.frameCount = frameCount
        self.interval = interval
        self.cycles = cycles
    }

    func play() {
        stop()
        guard !isHidden else { return }
        remainingFrames = frameCount * cycles
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.advance() }
        timer.tolerance = interval / 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        guard frame != 0 else { return }
        frame = 0
        onFrame?(frame)
    }

    private func advance() {
        frame = (frame + 1) % frameCount
        remainingFrames -= 1
        if remainingFrames == 0 {
            timer?.invalidate()
            timer = nil
        }
        onFrame?(frame)
    }
}
