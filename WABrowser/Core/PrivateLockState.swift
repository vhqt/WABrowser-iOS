import Foundation

public enum TabSpace: String, CaseIterable, Equatable, Sendable {
    case normal
    case privateMode
}

/// Pure, deterministic state machine governing mandatory automatic locking of Private (Incognito) tabs.
/// Auto-lock is always enforced by default and cannot be disabled.
public struct PrivateLockStateMachine: Equatable, Sendable {
    public private(set) var isLocked: Bool

    public init(isLocked: Bool = false) {
        self.isLocked = isLocked
    }

    /// Always locks private tabs when leaving Private mode if at least one private tab is open.
    public mutating func handleExitPrivateMode(hasPrivateTabs: Bool) {
        isLocked = hasPrivateTabs
    }

    /// Always locks private tabs when the app moves to `.inactive` or `.background`.
    public mutating func handleAppWillResignOrBackground(hasPrivateTabs: Bool) {
        isLocked = hasPrivateTabs
    }

    /// Clears lock state when the user successfully authenticates via Face ID / Touch ID / Passcode.
    public mutating func handleAuthenticationSucceeded() {
        isLocked = false
    }

    /// Clears lock state when all private tabs have been closed (nothing sensitive remains open).
    public mutating func handleAllPrivateTabsClosed() {
        isLocked = false
    }

    /// Returns whether private content must currently be shielded behind the lock screen.
    public func shouldProtectPrivateContent(hasPrivateTabs: Bool) -> Bool {
        hasPrivateTabs && isLocked
    }
}

/// Validates user-entered optional app fallback passcodes (4 to 8 numeric digits).
public enum PrivatePasscodeValidator {
    public static func validate(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 && trimmed.count <= 8 else {
            return "Mật khẩu cần từ 4 đến 8 chữ số."
        }
        guard trimmed.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            return "Mật khẩu chỉ gồm các chữ số 0–9."
        }
        return nil
    }
}
