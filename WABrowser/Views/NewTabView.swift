import SwiftUI

/// Ultra-minimalist New Tab page (supports both Normal and Private mode).
/// Strictly displays brand/mode identity and the unified search/address bar trigger.
/// Zero news, feeds, ads, or widgets.
public struct NewTabView: View {
    public let isPrivate: Bool
    public let onTapSearchBar: () -> Void
    public let onPasteAndGo: () -> Void

    public init(
        isPrivate: Bool = false,
        onTapSearchBar: @escaping () -> Void,
        onPasteAndGo: @escaping () -> Void
    ) {
        self.isPrivate = isPrivate
        self.onTapSearchBar = onTapSearchBar
        self.onPasteAndGo = onPasteAndGo
    }

    public var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 14) {
                if isPrivate {
                    ZStack {
                        Circle()
                            .fill(WATheme.privateBadgeFill)
                            .frame(width: 72, height: 72)

                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 30, weight: .medium))
                            .foregroundColor(WATheme.privateAccent)
                    }
                    .accessibilityHidden(true)

                    Text("Tab ẩn danh")
                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                } else {
                    Image("WABrowserLogo")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 76, height: 76)
                        .accessibilityHidden(true)

                    Text("WABrowser")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                }
            }
            .padding(.bottom, 28)

            Button(action: onTapSearchBar) {
                HStack(spacing: 10) {
                    Image(systemName: isPrivate ? "eye.slash" : "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(isPrivate ? WATheme.privateAccent : WATheme.accent)

                    Text(isPrivate ? "Tìm kiếm hoặc nhập địa chỉ ẩn danh" : "Tìm kiếm hoặc nhập địa chỉ web")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(.secondary)

                    Spacer()
                }
                .padding(.horizontal, 18)
                .frame(height: 50)
                .background(
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .fill(WATheme.secondarySurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 25, style: .continuous)
                                .stroke(isPrivate ? WATheme.privateAccent.opacity(0.45) : WATheme.hairline, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .accessibilityLabel(isPrivate ? "Tìm kiếm hoặc nhập địa chỉ ẩn danh" : "Tìm kiếm hoặc nhập địa chỉ web")
            .contextMenu {
                Button(action: onPasteAndGo) {
                    Label("Dán và truy cập", systemImage: "doc.on.clipboard")
                }
            }

            if isPrivate {
                Text("Cookies & dữ liệu phiên sẽ xóa khi đóng hết tab ẩn danh. Tự động khóa khi rời mục ẩn danh.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
                    .padding(.top, 16)
            }

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WATheme.primaryBackground)
    }
}
