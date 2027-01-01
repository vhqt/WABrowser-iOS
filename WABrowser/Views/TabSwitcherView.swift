import SwiftUI

/// Simple, lightweight Chrome-inspired 2-column Tab Switcher for iPhone with dedicated
/// Normal & Private (Incognito) sections, reliable individual tab close buttons,
/// unlimited Private tabs, and automatic Face ID / Passcode lock protection.
public struct TabSwitcherView: View {
    @ObservedObject public var store: BrowserStore
    @State private var showCloseAllConfirmation = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var isViewingPrivateSection: Bool {
        store.switcherSpace == .privateMode
    }

    private var displayedTabs: [BrowserTab] {
        isViewingPrivateSection ? store.privateTabs : store.tabs
    }

    private var canShowCloseAll: Bool {
        if isViewingPrivateSection {
            return !store.isPrivateContentLocked && !store.isScreenCaptured && !store.privateTabs.isEmpty
        }
        return !store.tabs.isEmpty
    }

    private var tabGridScrollView: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(displayedTabs) { tab in
                    TabCardView(
                        tab: tab,
                        isActive: tab.id == store.activeTabID && store.activeSpace == store.switcherSpace,
                        onSelect: { store.selectTab(tab.id) },
                        onClose: { store.closeTab(tab.id) }
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
        }
        .background(WATheme.switcherBackground)
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar

            if isViewingPrivateSection && store.isPrivateContentLocked {
                PrivateLockOverlayView(store: store, showReturnToNormalButton: false)
            } else if isViewingPrivateSection && store.isScreenCaptured {
                ScreenRecordingBlockedOverlayView(
                    showReturnToNormalButton: true,
                    onReturnToNormal: { store.setSwitcherSpace(.normal) }
                )
            } else if isViewingPrivateSection && store.privateTabs.isEmpty {
                emptyPrivateView
            } else if isViewingPrivateSection {
                SecureCaptureContainer(isProtected: true) {
                    tabGridScrollView
                }
            } else {
                tabGridScrollView
            }

            if !(isViewingPrivateSection && (store.isPrivateContentLocked || store.isScreenCaptured)) {
                bottomBar
            }
        }
        .background(WATheme.switcherBackground)
        .confirmationDialog(
            isViewingPrivateSection
                ? "Đóng tất cả \(store.privateTabCount) tab ẩn danh?"
                : "Đóng tất cả \(store.tabCount) tab thường đang mở?",
            isPresented: $showCloseAllConfirmation,
            titleVisibility: .visible
        ) {
            Button(
                isViewingPrivateSection ? "Đóng tất cả tab ẩn danh" : "Đóng tất cả tab",
                role: .destructive
            ) {
                if isViewingPrivateSection {
                    store.closeAllPrivateTabs()
                } else {
                    store.closeAllTabs()
                }
            }
            Button("Hủy", role: .cancel) {}
        }
    }

    private var headerBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if canShowCloseAll {
                    Button("Đóng tất cả") {
                        if displayedTabs.count > 1 {
                            showCloseAllConfirmation = true
                        } else if isViewingPrivateSection {
                            store.closeAllPrivateTabs()
                        } else {
                            store.closeAllTabs()
                        }
                    }
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(.red)
                    .frame(minWidth: 74, alignment: .leading)
                } else {
                    Color.clear
                        .frame(width: 74, height: 1)
                }

                Spacer(minLength: 4)

                spaceSegmentControl

                Spacer(minLength: 4)

                Button("Xong") {
                    store.dismissTabSwitcher()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(WATheme.accent)
                .frame(minWidth: 50, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(WATheme.primaryBackground)

            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)
        }
    }

    private var spaceSegmentControl: some View {
        HStack(spacing: 2) {
            segmentButton(
                title: "Thường (\(store.tabCount))",
                systemImage: "square.on.square",
                selected: store.switcherSpace == .normal,
                accentColor: WATheme.accent
            ) {
                store.setSwitcherSpace(.normal)
            }

            segmentButton(
                title: store.privateTabCount > 0 ? "Ẩn danh (\(store.privateTabCount))" : "Ẩn danh",
                systemImage: store.isPrivateContentLocked ? "lock.fill" : "eye.slash",
                selected: store.switcherSpace == .privateMode,
                accentColor: WATheme.privateAccent
            ) {
                store.setSwitcherSpace(.privateMode)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(WATheme.secondarySurface)
        )
    }

    private func segmentButton(
        title: String,
        systemImage: String,
        selected: Bool,
        accentColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(selected ? accentColor : .secondary)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(selected ? WATheme.cardSurface : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var emptyPrivateView: some View {
        VStack(spacing: 14) {
            Spacer()

            ZStack {
                Circle()
                    .fill(WATheme.privateBadgeFill)
                    .frame(width: 68, height: 68)
                Image(systemName: "eye.slash.fill")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundColor(WATheme.privateAccent)
            }

            Text("Chưa có tab ẩn danh nào")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)

            Text("Bạn có thể mở bao nhiêu tab ẩn danh tùy thích. Khi thoát khỏi mục ẩn danh hoặc rời ứng dụng, hệ thống sẽ tự động khóa bằng Face ID hoặc mật khẩu.")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 32)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WATheme.switcherBackground)
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)

            HStack {
                Spacer()
                Button(action: {
                    if isViewingPrivateSection {
                        store.createNewPrivateTab(select: true, focusAddressBar: false)
                    } else {
                        store.createNewNormalTab(select: true, focusAddressBar: false)
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                        Text(isViewingPrivateSection ? "Tab ẩn danh mới" : "Tab mới")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(isViewingPrivateSection ? WATheme.privateAccent : WATheme.accent)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isViewingPrivateSection ? "Tạo tab ẩn danh mới" : "Tạo tab mới")
                Spacer()
            }
            .padding(.vertical, 8)
            .background(WATheme.primaryBackground)
        }
    }
}

private struct TabCardView: View {
    @ObservedObject var tab: BrowserTab
    let isActive: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    private var activeBorderColor: Color {
        tab.isPrivate ? WATheme.privateAccent : WATheme.accent
    }

    var body: some View {
        VStack(spacing: 0) {
            // Card top bar: title selection button & completely separate individual close button (no gesture overlap)
            HStack(spacing: 4) {
                Button(action: onSelect) {
                    HStack(spacing: 6) {
                        Image(systemName: headerIconName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(isActive ? activeBorderColor : (tab.isPrivate ? WATheme.privateAccent : .secondary))

                        Text(tab.displayTitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        Spacer(minLength: 2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: onClose) {
                    ZStack {
                        Circle()
                            .fill(WATheme.secondarySurface)
                            .frame(width: 24, height: 24)
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đóng tab \(tab.displayTitle)")
            }
            .padding(.leading, 10)
            .padding(.trailing, 2)
            .frame(height: 36)
            .background(WATheme.cardSurface)

            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)

            // Preview area (tapping preview opens this tab)
            Button(action: onSelect) {
                ZStack {
                    WATheme.primaryBackground

                    if let image = tab.thumbnail {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                    } else if tab.isNewTab {
                        VStack(spacing: 8) {
                            if tab.isPrivate {
                                Image(systemName: "eye.slash.fill")
                                    .font(.system(size: 26, weight: .medium))
                                    .foregroundColor(WATheme.privateAccent)
                                Text("Tab ẩn danh")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                            } else {
                                Image("WABrowserLogo")
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 38, height: 38)
                                Text("Tab mới")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                        }
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: tab.isPrivate ? "eye.slash" : "globe")
                                .font(.system(size: 24, weight: .light))
                                .foregroundColor(activeBorderColor.opacity(0.85))
                            Text(tab.displayDomain)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                            if tab.isSuspended {
                                Text("Đã tối ưu RAM")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(activeBorderColor)
                            }
                        }
                    }
                }
                .frame(height: 172)
                .frame(maxWidth: .infinity)
                .clipped()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button(action: onSelect) {
                    Label("Mở tab này", systemImage: "safari")
                }
                Button(role: .destructive, action: onClose) {
                    Label("Đóng tab này", systemImage: "xmark.circle")
                }
            }
        }
        .background(WATheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isActive ? activeBorderColor : WATheme.hairline, lineWidth: isActive ? 2.2 : 1)
        )
    }

    private var headerIconName: String {
        if tab.isPrivate {
            return "eye.slash.fill"
        }
        if tab.isNewTab {
            return "sparkle"
        }
        return tab.isSecure ? "lock.fill" : "globe"
    }
}
