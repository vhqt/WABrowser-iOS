import Foundation

public enum TabSpace: String, CaseIterable, Equatable, Sendable {
    case normal
    case privateMode
}

/// Pure, deterministic state machine governing automatic locking of Private (Incognito) tabs.
/// Guarantees that whenever at least one private tab exists and locking is enabled, exiting
/// Private mode or leaving the app immediately locks access until re-authenticated.
public struct PrivateLockStateMachine: Equatable, Sendable {
    public private(set) var isLocked: Bool

    public init(isLocked: Bool = false) {
        self.isLocked = isLocked
    }

    /// Locks private tabs when the user leaves Private mode (e.g. switches to Normal tabs)
    /// if auto-lock is enabled and there is at least one open private tab.
    public mutating func handleExitPrivateMode(hasPrivateTabs: Bool, lockEnabled: Bool) {
        if lockEnabled && hasPrivateTabs {
            isLocked = true
        } else if !hasPrivateTabs {
            isLocked = false
        }
    }

    /// Locks private tabs when the app moves to `.inactive` or `.background`.
    public mutating func handleAppWillResignOrBackground(hasPrivateTabs: Bool, lockEnabled: Bool) {
        if lockEnabled && hasPrivateTabs {
            isLocked = true
        } else if !hasPrivateTabs {
            isLocked = false
        }
    }

    /// Clears lock state when the user successfully authenticates via Face ID / Touch ID / Passcode.
    public mutating func handleAuthenticationSucceeded() {
        isLocked = false
    }

    /// Clears lock state when all private tabs have been closed (nothing sensitive remains open).
    public mutating func handleAllPrivateTabsClosed() {
        isLocked = false
    }

    /// Synchronizes lock state when the user toggles the Private Lock setting.
    public mutating func handleLockSettingChanged(lockEnabled: Bool) {
        if !lockEnabled {
            isLocked = false
        }
    }

    /// Returns whether private content should currently be hidden behind the lock screen.
    public func shouldProtectPrivateContent(hasPrivateTabs: Bool, lockEnabled: Bool) -> Bool {
        lockEnabled && hasPrivateTabs && isLocked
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
