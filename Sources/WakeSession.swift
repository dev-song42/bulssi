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
    private let defaults: UserDefaults
    private static let displayKey = "keepsDisplayAwake"
    private var assertion: IOPMAssertionID?
    private var displayAssertion: IOPMAssertionID?
    private(set) var keepsDisplayAwake: Bool
    private var timer: Timer?
    private(set) var deadline: Date?
    var isOn: Bool { assertion != nil }
    var onChange: (() -> Void)?
    var onError: ((Error) -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        keepsDisplayAwake = defaults.bool(forKey: Self.displayKey)
    }

    private func makeAssertion(type: String, reason: String) throws -> IOPMAssertionID {
        var id = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &id)
        guard result == kIOReturnSuccess else { throw WakeError() }
        return id
    }

    private func updateDisplayAssertion(_ enabled: Bool) throws {
        if enabled && displayAssertion == nil {
            displayAssertion = try makeAssertion(type: kIOPMAssertionTypePreventUserIdleDisplaySleep,
                                                 reason: "불씨 · 화면 켜두기")
        } else if !enabled, let id = displayAssertion {
            guard IOPMAssertionRelease(id) == kIOReturnSuccess else { throw WakeError() }
            displayAssertion = nil
        }
    }

    func setKeepsDisplayAwake(_ enabled: Bool) throws {
        if isOn { try updateDisplayAssertion(enabled) }
        keepsDisplayAwake = enabled
        defaults.set(enabled, forKey: Self.displayKey)
    }

    func toggle() throws {
        if isOn { try stop() } else { try start(for: nil) }
    }

    func start(for duration: TimeInterval?) throws {
        if assertion == nil {
            assertion = try makeAssertion(type: kIOPMAssertionTypePreventUserIdleSystemSleep,
                                          reason: "불씨 · 자동 잠자기 방지")
            do { try updateDisplayAssertion(keepsDisplayAwake) }
            catch {
                try stop()
                throw error
            }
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
        try updateDisplayAssertion(false)
        if let id = assertion {
            guard IOPMAssertionRelease(id) == kIOReturnSuccess else {
                try updateDisplayAssertion(keepsDisplayAwake)
                throw WakeError()
            }
        }
        assertion = nil
        timer?.invalidate()
        timer = nil
        deadline = nil
        onChange?()
    }

    deinit {
        timer?.invalidate()
        if let id = displayAssertion { IOPMAssertionRelease(id) }
        if let id = assertion { IOPMAssertionRelease(id) }
    }
}
