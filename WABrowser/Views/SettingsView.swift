import SwiftUI

/// Minimalist Settings screen containing strictly the 5 essential preferences:
/// Adblock toggle + real status, Default Search Engine, Appearance (Light/Dark/System),
/// Privacy Policy & App Info, and App Version.
public struct SettingsView: View {
    @ObservedObject public var store: BrowserStore
    @ObservedObject public var adblockService: AdblockService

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
                    body: "WABrowser không ghi danh sách website đã truy cập hay danh sách tab vào bộ nhớ lâu dài. Các tab chỉ tồn tại trong phiên hoạt động hiện tại và chỉ 3 tùy chọn cài đặt (Adblock, công cụ tìm kiếm, giao diện sáng/tối) được lưu cục bộ."
                )

                infoBlock(
                    title: "Cookies & Dữ liệu từ website bên thứ ba",
                    body: "WABrowser sử dụng công cụ WKWebView tiêu chuẩn của Apple (WKWebsiteDataStore.default()) để tương thích tốt với website hiện đại. Do đó, các website bên thứ ba vẫn có thể lưu cookies hoặc phiên đăng nhập của riêng website đó trên thiết bị theo cơ chế chuẩn của iOS."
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
