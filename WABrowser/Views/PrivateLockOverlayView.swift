import SwiftUI

/// Clean native lock screen shielding Private (Incognito) tabs until the user authenticates
/// via Face ID / Touch ID / iPhone Passcode (or optional Keychain app passcode).
public struct PrivateLockOverlayView: View {
    @ObservedObject public var store: BrowserStore
    @ObservedObject public var authService: PrivateAuthService
    public let showReturnToNormalButton: Bool

    @State private var passcodeInput: String = ""
    @State private var showPasscodeEntry: Bool = false
    @State private var hasAutoTriggeredSystemAuth: Bool = false

    public init(
        store: BrowserStore,
        showReturnToNormalButton: Bool
    ) {
        self.store = store
        self.authService = store.privateAuthService
        self.showReturnToNormalButton = showReturnToNormalButton
    }

    public var body: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Circle()
                    .fill(WATheme.privateBadgeFill)
                    .frame(width: 76, height: 76)

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundColor(WATheme.privateAccent)
            }

            VStack(spacing: 6) {
                Text("Tab ẩn danh đã được khóa")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)

                Text("Đang bảo vệ \(store.privateTabCount) tab ẩn danh. Xác thực bằng Face ID hoặc mật khẩu để tiếp tục.")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 28)
            }

            if let errorMessage = store.privateAuthError, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }

            VStack(spacing: 12) {
                if authService.supportsDeviceAuthentication {
                    Button {
                        Task {
                            await store.unlockPrivateWithSystemAuth()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: authService.primaryAuthIconName)
                                .font(.system(size: 16, weight: .semibold))
                            Text(authService.primaryAuthLabel)
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: 280)
                        .frame(height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 23, style: .continuous)
                                .fill(WATheme.accent)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(authService.isAuthenticating)
                }

                if authService.hasCustomPasscode {
                    if showPasscodeEntry || !authService.supportsDeviceAuthentication {
                        customPasscodeInputBox
                    } else {
                        Button("Mở khóa bằng mật khẩu ẩn danh") {
                            showPasscodeEntry = true
                            store.privateAuthError = nil
                        }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(WATheme.accent)
                    }
                } else if !authService.supportsDeviceAuthentication {
                    Text("Bật Face ID/mật mã trong Cài đặt iPhone hoặc đặt mật khẩu ẩn danh riêng trong Cài đặt WABrowser.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                }

                if showReturnToNormalButton {
                    Button("Quay lại tab thường") {
                        store.returnToNormalBrowsing()
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.top, 4)
                }
            }
            .padding(.top, 6)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WATheme.primaryBackground.ignoresSafeArea())
        .onAppear {
            if !hasAutoTriggeredSystemAuth && authService.supportsDeviceAuthentication {
                hasAutoTriggeredSystemAuth = true
                Task {
                    await store.unlockPrivateWithSystemAuth()
                }
            }
        }
    }

    private var customPasscodeInputBox: some View {
        VStack(spacing: 10) {
            SecureField("Nhập mật khẩu ẩn danh", text: $passcodeInput)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .multilineTextAlignment(.center)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .padding(.horizontal, 16)
                .frame(maxWidth: 260)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(WATheme.secondarySurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(WATheme.hairline, lineWidth: 1)
                        )
                )

            Button {
                let success = store.unlockPrivateWithCustomPasscode(passcodeInput)
                if success {
                    passcodeInput = ""
                }
            } label: {
                Text("Xác nhận mật khẩu")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: 260)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(WATheme.privateAccent)
                    )
            }
            .buttonStyle(.plain)
            .disabled(passcodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
