import Foundation
import SwiftUI

/// Friendly, lightweight error view shown when a website cannot be loaded.
public struct WebErrorView: View {
    public let error: TabLoadError
    public let onRetry: () -> Void

    public var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: iconName)
                .font(.system(size: 40, weight: .light))
                .foregroundColor(WATheme.accent)

            Text(error.title)
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            Text(error.message)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)

            if let urlStr = error.failingURLString, !urlStr.isEmpty {
                Text(urlStr)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(.secondary.opacity(0.8))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .padding(.horizontal, 32)
            }

            Button(action: onRetry) {
                Text("Tải lại trang")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(WATheme.accent)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 6)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WATheme.primaryBackground)
    }

    private var iconName: String {
        switch error.code {
        case NSURLErrorNotConnectedToInternet, NSURLErrorDataNotAllowed, NSURLErrorNetworkConnectionLost:
            return "wifi.slash"
        case NSURLErrorSecureConnectionFailed,
             NSURLErrorServerCertificateHasBadDate,
             NSURLErrorServerCertificateUntrusted,
             NSURLErrorServerCertificateHasUnknownRoot,
             NSURLErrorServerCertificateNotYetValid,
             NSURLErrorClientCertificateRejected,
             NSURLErrorAppTransportSecurityRequiresSecureConnection:
            return "lock.slash"
        default:
            return "exclamationmark.triangle"
        }
    }
}
