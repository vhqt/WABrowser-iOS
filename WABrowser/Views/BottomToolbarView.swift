import SwiftUI

/// Minimalist bottom toolbar designed for comfortable one-hand iPhone operation.
/// Contains strictly 5 core controls: Back, Forward, New Tab (+), Tab Switcher (count), and Settings.
public struct BottomToolbarView: View {
    @ObservedObject public var tab: BrowserTab
    public let tabCount: Int
    public let onBack: () -> Void
    public let onForward: () -> Void
    public let onNewTab: () -> Void
    public let onShowTabs: () -> Void
    public let onShowSettings: () -> Void

    public var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(WATheme.hairline)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                toolbarButton(
                    systemName: "chevron.left",
                    label: "Quay lại",
                    disabled: !tab.canGoBack,
                    action: onBack
                )

                toolbarButton(
                    systemName: "chevron.right",
                    label: "Tiến tới",
                    disabled: !tab.canGoForward,
                    action: onForward
                )

                Button(action: onNewTab) {
                    ZStack {
                        Circle()
                            .fill(WATheme.accentSoftFill)
                            .frame(width: 34, height: 34)
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(WATheme.accent)
                    }
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tạo tab mới")

                Button(action: onShowTabs) {
                    TabCountBadgeView(count: tabCount)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Quản lý tab")
                .accessibilityValue("\(tabCount) tab đang mở")

                toolbarButton(
                    systemName: "ellipsis",
                    label: "Cài đặt",
                    disabled: false,
                    action: onShowSettings
                )
            }
            .padding(.horizontal, 6)
            .padding(.top, 2)
            .background(WATheme.primaryBackground)
        }
    }

    private func toolbarButton(
        systemName: String,
        label: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(disabled ? Color.secondary.opacity(0.35) : .primary)
                .frame(maxWidth: .infinity, minHeight: 46)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
    }
}

private struct TabCountBadgeView: View {
    let count: Int

    private var badgeText: String {
        count > 99 ? "99+" : "\(max(1, count))"
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Color.primary, lineWidth: 1.7)
                .frame(width: 23, height: 23)

            Text(badgeText)
                .font(.system(size: count > 99 ? 9 : 12, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
                .minimumScaleFactor(0.7)
        }
    }
}
