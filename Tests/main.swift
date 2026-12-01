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

func checkPower(system: Bool, display: Bool) throws {
    let command = Process()
    command.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    command.arguments = ["-g", "assertions"]
    let pipe = Pipe()
    command.standardOutput = pipe
    try command.run()
    let report = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    command.waitUntilExit()
    check(command.terminationStatus == 0, "Cannot read system power assertions")
    let owner = "pid \(ProcessInfo.processInfo.processIdentifier)("
    let assertions = report.components(separatedBy: .newlines).filter { $0.contains(owner) }
    check(assertions.contains { $0.contains("PreventUserIdleSystemSleep") } == system, "System assertion: \(assertions)")
    check(assertions.contains { $0.contains("PreventUserIdleDisplaySleep") } == display, "Display assertion: \(assertions)")
}

let suite = "bulssi.display.tests." + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
let screenSession = WakeSession(defaults: defaults)
check(!screenSession.keepsDisplayAwake, "Display may sleep by default")
try screenSession.start(for: 60)
let originalDeadline = screenSession.deadline
try checkPower(system: true, display: false)
try screenSession.setKeepsDisplayAwake(true)
try checkPower(system: true, display: true)
check(screenSession.deadline == originalDeadline, "Changing display preference restarted timer")
try screenSession.setKeepsDisplayAwake(false)
try checkPower(system: true, display: false)
try screenSession.stop()
try screenSession.setKeepsDisplayAwake(true)
try checkPower(system: false, display: false)
let reopened = WakeSession(defaults: defaults)
check(reopened.keepsDisplayAwake, "Saved display preference survives relaunch")
try reopened.toggle()
try checkPower(system: true, display: true)
try reopened.toggle()
try checkPower(system: false, display: false)
try reopened.start(for: 0.15)
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.35))
try checkPower(system: false, display: false)
check(!reopened.isOn && reopened.keepsDisplayAwake, "Timer clears power requests and remembers the option")
print("PASS: display preference, live changes, system power assertions, manual stop and expiry")
