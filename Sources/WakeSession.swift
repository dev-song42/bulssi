import Foundation
import IOKit.pwr_mgt

func tryDuration(_ hours: String, _ minutes: String) -> TimeInterval? {
    func component(_ input: String) -> Int? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return text.isEmpty ? 0 : Int(text)
    }
    guard let h = component(hours), let m = component(minutes) else { return nil }
    let seconds = Double(h) * 3600 + Double(m) * 60
    guard seconds > 0, seconds < Date.distantFuture.timeIntervalSinceNow else { return nil }
    return seconds
}

struct WakeError: LocalizedError {
    var errorDescription: String? { "맥의 잠자기 방지 상태를 변경하지 못했어요. 다시 시도해 주세요." }
}

final class WakeSession {
    private var assertion: IOPMAssertionID?
    private var timer: Timer?
    private(set) var deadline: Date?
    var isOn: Bool { assertion != nil }
    var onChange: (() -> Void)?
    var onError: ((Error) -> Void)?

    func toggle() throws {
        if isOn { try stop() } else { try start(for: nil) }
    }

    func start(for duration: TimeInterval?) throws {
        if assertion == nil {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "불씨 · 자동 잠자기 방지" as CFString, &id)
            guard result == kIOReturnSuccess else { throw WakeError() }
            assertion = id
        }
        timer?.invalidate()
        timer = nil
        deadline = duration.map { Date(timeIntervalSinceNow: $0) }
        if let deadline {
            let expiry = Timer(fire: deadline, interval: 0, repeats: false) { [weak self] _ in
                self?.expireIfDue()
            }
            timer = expiry
            RunLoop.main.add(expiry, forMode: .common)
        }
        onChange?()
    }

    func expireIfDue() {
        guard let deadline, deadline <= Date() else { return }
        do { try stop() } catch { onError?(error) }
    }

    func stop() throws {
        if let id = assertion {
            guard IOPMAssertionRelease(id) == kIOReturnSuccess else { throw WakeError() }
        }
        assertion = nil
        timer?.invalidate()
        timer = nil
        deadline = nil
        onChange?()
    }

    deinit {
        timer?.invalidate()
        if let id = assertion { IOPMAssertionRelease(id) }
    }
}
