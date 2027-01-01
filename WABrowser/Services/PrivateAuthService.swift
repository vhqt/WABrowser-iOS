import Combine
import CryptoKit
import Foundation
import LocalAuthentication
import Security

public enum PrivateAuthOutcome: Equatable {
    case authenticated
    case cancelled
    case unavailable(String)
    case failed(String)
}

/// Manages Face ID / Touch ID / iPhone Passcode (`LocalAuthentication`) and an optional
/// Keychain-backed app passcode fallback for locking Private (Incognito) tabs.
@MainActor
public final class PrivateAuthService: ObservableObject {
    @Published public private(set) var hasCustomPasscode: Bool = false
    @Published public private(set) var isAuthenticating: Bool = false

    private let keychainService = "com.vhqt.WABrowser.privateLock"
    private let keychainAccount = "privatePasscodeDigest"

    public init() {
        self.hasCustomPasscode = readKeychainPasscodeRecord() != nil
    }

    public var supportsDeviceAuthentication: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    public var supportsBiometrics: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    public var primaryAuthLabel: String {
        let context = LAContext()
        var error: NSError?
        let canDeviceAuth = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)

        if canDeviceAuth {
            switch context.biometryType {
            case .faceID:
                return "Mở khóa bằng Face ID / Mật mã"
            case .touchID:
                return "Mở khóa bằng Touch ID / Mật mã"
            default:
                return "Mở khóa bằng mật mã iPhone"
            }
        }

        if hasCustomPasscode {
            return "Mở khóa bằng mật khẩu ẩn danh"
        }
        return "Mở khóa tab ẩn danh"
    }

    public var primaryAuthIconName: String {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            switch context.biometryType {
            case .faceID: return "faceid"
            case .touchID: return "touchid"
            default: return "lock.fill"
            }
        }
        return "key.fill"
    }

    /// Evaluates Face ID / Touch ID with automatic fallback to iPhone Passcode (`.deviceOwnerAuthentication`).
    public func authenticateWithSystem(
        reason: String = "Mở khóa các tab ẩn danh trong WABrowser"
    ) async -> PrivateAuthOutcome {
        guard !isAuthenticating else { return .cancelled }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedFallbackTitle = "Nhập mật mã"
        context.localizedCancelTitle = "Hủy"

        var canEvalError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &canEvalError) else {
            let msg = formatAuthUnavailableMessage(canEvalError)
            return .unavailable(msg)
        }

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, evalError in
                if success {
                    continuation.resume(returning: .authenticated)
                    return
                }

                let nsError = evalError as NSError?
                let code = nsError.map { LAError.Code(rawValue: $0.code) } ?? nil
                switch code {
                case .userCancel, .systemCancel, .appCancel:
                    continuation.resume(returning: .cancelled)
                case .passcodeNotSet, .biometryNotAvailable, .biometryNotEnrolled:
                    continuation.resume(returning: .unavailable(Self.formatUnavailableStatic(nsError)))
                default:
                    continuation.resume(returning: .failed("Xác thực không thành công. Vui lòng thử lại."))
                }
            }
        }
    }

    // MARK: - Optional / Fallback Custom App Passcode (Stored Salted SHA-256 in iOS Keychain)

    @discardableResult
    public func setCustomPasscode(_ rawPasscode: String) -> String? {
        if let validationError = PrivatePasscodeValidator.validate(rawPasscode) {
            return validationError
        }
        let clean = rawPasscode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let record = makeSaltedDigestRecord(for: clean) else {
            return "Không thể tạo khóa bảo vệ mật khẩu."
        }
        guard saveKeychainPasscodeRecord(record) else {
            return "Không thể lưu mật khẩu vào Keychain thiết bị."
        }
        hasCustomPasscode = true
        return nil
    }

    public func verifyCustomPasscode(_ rawPasscode: String) -> Bool {
        let clean = rawPasscode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let stored = readKeychainPasscodeRecord() else {
            return false
        }
        let parts = stored.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return false }
        let saltHex = String(parts[0])
        let expectedHashHex = String(parts[1])
        let candidateHashHex = sha256Hex(saltHex: saltHex, passcode: clean)
        return constantTimeEqual(candidateHashHex, expectedHashHex)
    }

    public func clearCustomPasscode() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
        hasCustomPasscode = false
    }

    // MARK: - Private Crypto & Keychain Helpers

    private func makeSaltedDigestRecord(for passcode: String) -> String? {
        var salt = [UInt8](repeating: 0, count: 16)
        let status = SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt)
        guard status == errSecSuccess else { return nil }
        let saltHex = salt.map { String(format: "%02x", $0) }.joined()
        let hashHex = sha256Hex(saltHex: saltHex, passcode: passcode)
        return "\(saltHex):\(hashHex)"
    }

    private func sha256Hex(saltHex: String, passcode: String) -> String {
        let input = Data("\(saltHex):\(passcode)".utf8)
        let digest = SHA256.hash(data: input)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func constantTimeEqual(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.utf8)
        let b = Array(rhs.utf8)
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for idx in 0..<a.count {
            diff |= a[idx] ^ b[idx]
        }
        return diff == 0
    }

    private func saveKeychainPasscodeRecord(_ record: String) -> Bool {
        let data = Data(record.utf8)
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: data
        ]
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    private func readKeychainPasscodeRecord() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let str = String(data: data, encoding: .utf8),
              !str.isEmpty else {
            return nil
        }
        return str
    }

    private func formatAuthUnavailableMessage(_ error: NSError?) -> String {
        Self.formatUnavailableStatic(error)
    }

    private nonisolated static func formatUnavailableStatic(_ error: NSError?) -> String {
        guard let error, let code = LAError.Code(rawValue: error.code) else {
            return "Thiết bị chưa bật Face ID hoặc mật mã iPhone. Bạn có thể đặt mật khẩu ẩn danh riêng ngay bên dưới."
        }
        switch code {
        case .passcodeNotSet:
            return "iPhone chưa đặt mật mã hệ thống. Hãy bật mật mã iPhone hoặc đặt mật khẩu ẩn danh riêng."
        case .biometryLockout:
            return "Face ID/Touch ID đang tạm khóa do thử sai nhiều lần. Vui lòng nhập mật mã."
        default:
            return "Face ID/Touch ID không khả dụng trên thiết bị này. Hãy dùng mật mã hoặc mật khẩu ẩn danh."
        }
    }
}
