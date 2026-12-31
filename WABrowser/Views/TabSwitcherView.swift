import SwiftUI

/// Simple, lightweight Chrome-inspired 2-column Tab Switcher for iPhone.
/// Zero 3D transforms or resource-heavy animations.
public struct TabSwitcherView: View {
    @ObservedObject public var store: BrowserStore
    @State private var showCloseAllConfirmation = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    public var body: some View {
        VStack(spacing: 0) {
            headerBar

            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(store.tabs) { tab in
                        TabCardView(
                            tab: tab,
                            isActive: tab.id == store.activeTabID,
                            onSelect: { store.selectTab(tab.id) },
                            onClose: { store.closeTab(tab.id) }
                        )
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }
            .background(WATheme.switcherBackground)

            bottomBar
        }
        .background(WATheme.switcherBackground)
        .confirmationDialog(
            "Đóng tất cả \(store.tabCount) tab đang mở?",
            isPresented: $showCloseAllConfirmation,
            titleVisibility: .visible
        ) {
            Button("Đóng tất cả tab", role: .destructive) {
                store.closeAllTabs()
            }
            Button("Hủy", role: .cancel) {}
        }
    }

    private var headerBar: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Đóng tất cả") {
                    if store.tabCount > 1 {
                        showCloseAllConfirmation = true
                    } else {
                        store.closeAllTabs()
                    }
                }
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(.red)

                Spacer()

                Text("\(store.tabCount) tab")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)

                Spacer()

                Button("Xong") {
                    store.isShowingTabSwitcher = false
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(WATheme.accent)
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(WATheme.primaryBackground)

            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)

            HStack {
                Spacer()
                Button(action: {
                    store.createNewTab(select: true, focusAddressBar: false)
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                        Text("Tab mới")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(WATheme.accent)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tạo tab mới")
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

    var body: some View {
        VStack(spacing: 0) {
            // Card top bar
            HStack(spacing: 6) {
                Image(systemName: tab.isNewTab ? "sparkle" : (tab.isSecure ? "lock.fill" : "globe"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(isActive ? WATheme.accent : .secondary)

                Text(tab.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 2)

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đóng tab \(tab.displayTitle)")
            }
            .padding(.leading, 10)
            .padding(.trailing, 4)
            .frame(height: 34)
            .background(WATheme.cardSurface)

            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)

            // Preview area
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
                        Image("WABrowserLogo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 38, height: 38)
                        Text("Tab mới")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "globe")
                            .font(.system(size: 24, weight: .light))
                            .foregroundColor(WATheme.accent.opacity(0.8))
                        Text(tab.displayDomain)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                        if tab.isSuspended {
                            Text("Đã tối ưu RAM")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(WATheme.accent)
                        }
                    }
                }
            }
            .frame(height: 175)
            .clipped()
        }
        .background(WATheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isActive ? WATheme.accent : WATheme.hairline, lineWidth: isActive ? 2.2 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture(perform: onSelect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}
