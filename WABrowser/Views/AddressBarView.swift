import SwiftUI

/// Compact Chrome-inspired unified address & search bar with inline reload/stop,
/// Private mode indicator, and progress indicator.
public struct AddressBarView: View {
    @ObservedObject public var tab: BrowserTab
    @Binding public var isEditing: Bool
    @Binding public var inputText: String

    public let onSubmit: (String) -> Void
    public let onReloadOrStop: () -> Void
    public let onCopyAddress: () -> Void
    public let onPasteAndGo: () -> Void

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if isEditing {
                    editingBar
                } else {
                    displayBar
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(WATheme.primaryBackground)

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(WATheme.hairline)
                    .frame(height: 0.5)

                if tab.isLoading && tab.estimatedProgress > 0.01 && tab.estimatedProgress < 1.0 {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(tab.isPrivate ? WATheme.privateAccent : WATheme.accent)
                            .frame(width: max(12, geo.size.width * CGFloat(tab.estimatedProgress)), height: 2)
                            .animation(.linear(duration: 0.15), value: tab.estimatedProgress)
                    }
                    .frame(height: 2)
                }
            }
            .frame(height: 2)
        }
    }

    private var displayBar: some View {
        HStack(spacing: 6) {
            Button(action: beginEditing) {
                HStack(spacing: 6) {
                    if tab.isPrivate {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(WATheme.privateAccent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(WATheme.privateBadgeFill)
                            )
                    }

                    Image(systemName: leadingIconName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(tab.isSecure ? WATheme.accent : .secondary)

                    Text(displayLabel)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(tab.url == nil ? .secondary : .primary)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tab.isPrivate ? "Thanh địa chỉ ẩn danh" : "Thanh địa chỉ")
            .accessibilityValue(displayLabel)
            .contextMenu {
                if tab.url != nil {
                    Button(action: onCopyAddress) {
                        Label("Sao chép địa chỉ", systemImage: "doc.on.doc")
                    }
                }
                Button(action: onPasteAndGo) {
                    Label("Dán và truy cập", systemImage: "doc.on.clipboard")
                }
            }

            if tab.url != nil || tab.loadError != nil {
                Button(action: onReloadOrStop) {
                    Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.isLoading ? "Dừng tải trang" : "Tải lại trang")
            }
        }
        .padding(.leading, tab.isPrivate ? 8 : 14)
        .padding(.trailing, 6)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(WATheme.secondarySurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(tab.isPrivate ? WATheme.privateAccent.opacity(0.45) : Color.clear, lineWidth: 1)
                )
        )
    }

    private var editingBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: tab.isPrivate ? "eye.slash" : "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(tab.isPrivate ? WATheme.privateAccent : WATheme.accent)

                OmniboxTextField(
                    text: $inputText,
                    isFocused: $isEditing,
                    placeholder: tab.isPrivate ? "Tìm kiếm hoặc nhập địa chỉ ẩn danh" : "Tìm kiếm hoặc nhập địa chỉ web",
                    onSubmit: { submitted in
                        onSubmit(submitted)
                    },
                    onCancel: {
                        isEditing = false
                    }
                )
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(WATheme.secondarySurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke((tab.isPrivate ? WATheme.privateAccent : WATheme.accent).opacity(0.65), lineWidth: 1.2)
                    )
            )

            Button("Hủy") {
                isEditing = false
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(WATheme.accent)
        }
    }

    private var leadingIconName: String {
        if tab.url == nil {
            return "magnifyingglass"
        }
        return tab.isSecure ? "lock.fill" : "globe"
    }

    private var displayLabel: String {
        let domain = tab.displayDomain
        if !domain.isEmpty { return domain }
        return tab.isPrivate ? "Tìm kiếm hoặc nhập địa chỉ ẩn danh" : "Tìm kiếm hoặc nhập địa chỉ web"
    }

    private func beginEditing() {
        inputText = tab.url?.absoluteString ?? ""
        isEditing = true
    }
}
