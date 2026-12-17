import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else { fatalError(message) }
}

func run(until done: () -> Bool) {
    let end = Date(timeIntervalSinceNow: 2)
    while !done() && Date() < end { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.005)) }
}

let animator = FlameAnimator(frameCount: 4, interval: 0.01, cycles: 2)
var shown: [Int] = []
animator.onFrame = { shown.append($0) }

animator.play()
check(animator.isRunning, "Plays after a state change")
run { !animator.isRunning }
check(!animator.isRunning, "Stops by itself after a few cycles")
check(shown == [1, 2, 3, 0, 1, 2, 3, 0], "Plays whole cycles and rests on the first frame: \(shown)")

shown = []
animator.play()
run { !shown.isEmpty }
animator.isHidden = true
check(!animator.isRunning && animator.frame == 0 && shown.last == 0, "Hidden screen stops on the rest frame: \(shown)")
animator.play()
check(!animator.isRunning, "Stays still while the screen is hidden")
animator.isHidden = false
animator.play()
check(animator.isRunning, "Plays again once the screen is visible")
animator.stop()
check(!animator.isRunning && animator.frame == 0, "Stop rests on the first frame")
print("PASS: brief animation, rest frame, hidden screen, resume")
