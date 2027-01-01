import SwiftUI

/// Minimalist Settings screen containing strictly the essential preferences:
/// Adblock toggle + real status, Private Mode auto-lock (Face ID / Passcode),
/// Default Search Engine, Appearance (Light/Dark/System), Privacy Policy & App Info, and App Version.
public struct SettingsView: View {
    @ObservedObject public var store: BrowserStore
    @ObservedObject public var adblockService: AdblockService
    @ObservedObject public var privateAuthService: PrivateAuthService

    @State private var isShowingPasscodeSheet = false
    private let versionInfo = AppVersionInfo.current()

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(
                        "Chặn quảng cáo (Adblock)",
                        isOn: Binding(
                            get: { store.adblockEnabled },
                            set: { store.setAdblockEnabled($0) }
                        )
                    )
                    .tint(WATheme.accent)

                    HStack {
                        Text("Trạng thái thực tế")
                            .foregroundColor(.secondary)
                        Spacer()
                        HStack(spacing: 6) {
                            Circle()
                                .fill(statusDotColor)
                                .frame(width: 8, height: 8)
                            Text(adblockService.status.shortLabel)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)
                        }
                    }
                    .font(.system(size: 14))
                } header: {
                    Text("Adblock")
                } footer: {
                    Text(AdblockRuleCatalog.limitationsNote)
                }

                Section {
                    HStack {
                        Label("Khóa khi thoát ẩn danh", systemImage: "lock.shield")
                            .foregroundColor(.primary)
                        Spacer()
                        Text("Mặc định")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(WATheme.accent)
                    }

                    HStack {
                        Label("Chặn chụp & quay màn hình", systemImage: "eye.slash")
                            .foregroundColor(.primary)
                        Spacer()
                        Text("Mặc định")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(WATheme.accent)
                    }

                    Button {
                        isShowingPasscodeSheet = true
                    } label: {
                        HStack {
                            Text(privateAuthService.hasCustomPasscode ? "Đổi / xóa mật khẩu ẩn danh" : "Đặt mật khẩu ẩn danh riêng")
                                .foregroundColor(store.isPrivateContentLocked ? .secondary : .primary)
                            Spacer()
                            Text(privateAuthService.hasCustomPasscode ? "Đã đặt" : "Tùy chọn")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                        }
                    }
                    .disabled(store.isPrivateContentLocked)
                } header: {
                    Text("Ẩn danh & Bảo vệ mặc định")
                } footer: {
                    Text(
                        store.isPrivateContentLocked
                            ? "Các tab ẩn danh đang được khóa. Hãy mở khóa mục ẩn danh trước khi thay đổi mật khẩu riêng."
                            : "Chế độ Ẩn danh luôn tự động khóa bằng Face ID / Touch ID / Mật mã iPhone khi thoát và chặn chụp / quay màn hình theo mặc định."
                    )
                }

                Section("Tìm kiếm & Giao diện") {
                    Picker(
                        "Công cụ tìm kiếm",
                        selection: Binding(
                            get: { store.searchEngine },
                            set: { store.setSearchEngine($0) }
                        )
                    ) {
                        ForEach(SearchEngine.allCases) { engine in
                            Text(engine.displayName).tag(engine)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Giao diện")
                            .font(.system(size: 15))
                        Picker(
                            "Giao diện",
                            selection: Binding(
                                get: { store.appearanceMode },
                                set: { store.setAppearanceMode($0) }
                            )
                        ) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 2)
                }

                Section("Thông tin") {
                    NavigationLink {
                        PrivacyAndAboutView(versionInfo: versionInfo)
                    } label: {
                        Label("Quyền riêng tư & Thông tin ứng dụng", systemImage: "hand.raised")
                    }

                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text(versionInfo.formatted)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") {
                        store.isShowingSettings = false
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(WATheme.accent)
                }
            }
            .sheet(isPresented: $isShowingPasscodeSheet) {
                PrivatePasscodeSetupSheet(authService: privateAuthService)
                    .preferredColorScheme(store.preferredColorScheme)
            }
        }
    }

    private var statusDotColor: Color {
        switch adblockService.status {
        case .active: return .green
        case .compiling: return .orange
        case .disabled: return .secondary
        case .failed: return .red
        }
    }
}

private struct PrivatePasscodeSetupSheet: View {
    @ObservedObject var authService: PrivateAuthService
    @Environment(\.dismiss) private var dismiss

    @State private var passcode: String = ""
    @State private var confirmPasscode: String = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Mật khẩu mới (4–8 chữ số)", text: $passcode)
                        .keyboardType(.numberPad)
                    SecureField("Nhập lại mật khẩu", text: $confirmPasscode)
                        .keyboardType(.numberPad)
                } header: {
                    Text("Mật khẩu riêng cho mục Ẩn danh")
                } footer: {
                    Text("Mật khẩu được băm SHA-256 kèm salt ngẫu nhiên và lưu trong iOS Keychain. Có thể dùng song song hoặc thay thế khi thiết bị không bật Face ID.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.system(size: 13))
                            .foregroundColor(.red)
                    }
                }

                Section {
                    Button("Lưu mật khẩu") {
                        savePasscode()
                    }
                    .foregroundColor(WATheme.accent)

                    if authService.hasCustomPasscode {
                        Button("Xóa mật khẩu riêng (dùng Face ID / Mật mã iPhone)", role: .destructive) {
                            authService.clearCustomPasscode()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Mật khẩu ẩn danh")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Hủy") { dismiss() }
                }
            }
        }
    }

    private func savePasscode() {
        if let validationErr = PrivatePasscodeValidator.validate(passcode) {
            errorMessage = validationErr
            return
        }
        guard passcode.trimmingCharacters(in: .whitespacesAndNewlines)
            == confirmPasscode.trimmingCharacters(in: .whitespacesAndNewlines) else {
            errorMessage = "Mật khẩu nhập lại không khớp."
            return
        }
        if let saveErr = authService.setCustomPasscode(passcode) {
            errorMessage = saveErr
            return
        }
        dismiss()
    }
}

private struct PrivacyAndAboutView: View {
    let versionInfo: AppVersionInfo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    Image("WABrowserLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("WABrowser")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                        Text("Phiên bản \(versionInfo.formatted) · Dành cho iPhone")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.bottom, 4)

                infoBlock(
                    title: "Không tài khoản, không theo dõi",
                    body: "WABrowser không yêu cầu đăng nhập ứng dụng, không đồng bộ đám mây, không thu thập dữ liệu hành vi và không gửi thông tin duyệt web về máy chủ bên ngoài."
                )

                infoBlock(
                    title: "Không lưu lịch sử duyệt web",
                    body: "WABrowser không ghi danh sách website đã truy cập hay danh sách tab vào bộ nhớ lâu dài. Các tab chỉ tồn tại trong phiên hoạt động hiện tại và chỉ các tùy chọn cài đặt cơ bản được lưu cục bộ."
                )

                infoBlock(
                    title: "Chế độ Ẩn danh, Khóa tự động & Chặn chụp màn hình",
                    body: "Các tab trong mục Ẩn danh sử dụng kho dữ liệu tạm không lưu đĩa (WKWebsiteDataStore.nonPersistent()), tách biệt hoàn toàn khỏi tab thường và bị xóa sạch ngay khi đóng hết tab ẩn danh. Tính năng tự động khóa bằng Face ID / Touch ID / mật mã khi thoát và chặn chụp / quay màn hình trong tab ẩn danh luôn được bật mặc định để bảo vệ quyền riêng tư."
                )

                infoBlock(
                    title: "Cookies & Dữ liệu từ website bên thứ ba (tab thường)",
                    body: "Tab thường sử dụng WKWebView tiêu chuẩn của Apple (WKWebsiteDataStore.default()) để tương thích tốt với website hiện đại. Do đó, các website bên thứ ba vẫn có thể lưu cookies hoặc phiên đăng nhập của riêng website đó trên thiết bị theo cơ chế chuẩn của iOS."
                )

                infoBlock(
                    title: "Giới hạn của Adblock trên WKWebView",
                    body: AdblockRuleCatalog.limitationsNote
                )

                infoBlock(
                    title: "Bảo mật kết nối HTTPS/TLS",
                    body: "WABrowser tuân thủ đầy đủ cơ chế App Transport Security (ATS) và kiểm tra chứng chỉ HTTPS/TLS mặc định của iOS, không vô hiệu hóa các lớp bảo vệ mạng của hệ thống."
                )
            }
            .padding(20)
        }
        .background(WATheme.primaryBackground)
        .navigationTitle("Quyền riêng tư & Thông tin")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func infoBlock(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.primary)
            Text(body)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
