import SwiftUI

/// Ultra-minimalist New Tab page containing strictly the WABrowser brand identity
/// and the unified search/address bar trigger. Zero news, feeds, ads, or widgets.
public struct NewTabView: View {
    public let onTapSearchBar: () -> Void
    public let onPasteAndGo: () -> Void

    public var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 14) {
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
            .padding(.bottom, 28)

            Button(action: onTapSearchBar) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(WATheme.accent)

                    Text("Tìm kiếm hoặc nhập địa chỉ web")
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
                                .stroke(WATheme.hairline, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .accessibilityLabel("Tìm kiếm hoặc nhập địa chỉ web")
            .contextMenu {
                Button(action: onPasteAndGo) {
                    Label("Dán và truy cập", systemImage: "doc.on.clipboard")
                }
            }

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WATheme.primaryBackground)
    }
}
