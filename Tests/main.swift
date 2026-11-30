import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else { fatalError(message) }
}

let session = WakeSession()
check(!session.isOn, "Must launch off")
check(tryDuration("1", "30") == 5400, "Hours and minutes")
check(tryDuration("", "25") == 1500, "Minutes only")
check(tryDuration("0", "0") == nil && tryDuration("-1", "5") == nil, "Reject invalid time")
try session.toggle()
check(session.isOn && session.deadline == nil, "One click starts an indefinite session")
try session.start(for: 0.15)
try session.start(for: 1)
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
check(session.isOn, "Replacing a timer must cancel its previous expiry")
try session.toggle()
check(!session.isOn && session.deadline == nil, "Click during timer turns off")
try session.start(for: 0.1)
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.35))
check(!session.isOn && session.deadline == nil, "Expiry turns off")
try session.toggle()
check(session.isOn && session.deadline == nil, "Next click starts without timer")
try session.stop()
print("PASS: durations, toggle, replace, cancel, expiry, restart")
