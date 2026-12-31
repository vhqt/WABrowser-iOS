import Foundation

public struct TabLoadError: Equatable, Sendable {
    public let title: String
    public let message: String
    public let failingURLString: String?
    public let code: Int

    public init(title: String, message: String, failingURLString: String? = nil, code: Int = 0) {
        self.title = title
        self.message = message
        self.failingURLString = failingURLString
        self.code = code
    }
}

public enum WebErrorFormatter {
    /// Converts `NSError` domain/code from `WKNavigationDelegate` into a clear, user-friendly
    /// Vietnamese error model. Returns `nil` for benign cancellations (e.g. user pressed Stop or redirected).
    public static func format(domain: String, code: Int, failingURL: URL?) -> TabLoadError? {
        let urlString = failingURL?.absoluteString

        // Benign cancellations / frame handoffs that should NOT show an error screen.
        if domain == NSURLErrorDomain && code == NSURLErrorCancelled {
            return nil
        }
        if domain == "WebKitErrorDomain" && (code == 102 || code == 204) {
            // 102: Frame load interrupted (e.g. redirect or policy cancel)
            // 204: Plug-in handled load
            return nil
        }

        if domain == NSURLErrorDomain {
            switch code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorDataNotAllowed:
                return TabLoadError(
                    title: "Không có kết nối Internet",
                    message: "Kiểm tra kết nối Wi-Fi hoặc dữ liệu di động trên iPhone rồi thử tải lại trang.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
                return TabLoadError(
                    title: "Không tìm thấy trang web",
                    message: "Không thể tìm thấy máy chủ cho địa chỉ này. Hãy kiểm tra lại chính tả tên miền.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorTimedOut:
                return TabLoadError(
                    title: "Trang web phản hồi quá lâu",
                    message: "Kết nối tới máy chủ đã hết thời gian chờ. Vui lòng thử tải lại sau giây lát.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorCannotConnectToHost:
                return TabLoadError(
                    title: "Không thể kết nối máy chủ",
                    message: "Máy chủ trang web hiện không phản hồi hoặc đang bảo trì.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorNetworkConnectionLost:
                return TabLoadError(
                    title: "Kết nối mạng bị gián đoạn",
                    message: "Đường truyền mạng vừa bị ngắt trong lúc tải trang. Hãy nhấn tải lại.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorHTTPTooManyRedirects:
                return TabLoadError(
                    title: "Quá nhiều lần chuyển hướng",
                    message: "Trang web này chuyển hướng liên tục và không thể hoàn tất tải trang.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorBadURL, NSURLErrorUnsupportedURL:
                return TabLoadError(
                    title: "Địa chỉ web không hợp lệ",
                    message: "Liên kết bạn mở không đúng định dạng hoặc sử dụng giao thức không được hỗ trợ.",
                    failingURLString: urlString,
                    code: code
                )
            case NSURLErrorSecureConnectionFailed,
                 NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateUntrusted,
                 NSURLErrorServerCertificateHasUnknownRoot,
                 NSURLErrorServerCertificateNotYetValid,
                 NSURLErrorClientCertificateRejected,
                 NSURLErrorAppTransportSecurityRequiresSecureConnection:
                return TabLoadError(
                    title: "Kết nối không an toàn",
                    message: "WABrowser đã chặn tải trang vì chứng chỉ bảo mật HTTPS/TLS của máy chủ không hợp lệ hoặc không được tin cậy.",
                    failingURLString: urlString,
                    code: code
                )
            default:
                break
            }
        }

        return TabLoadError(
            title: "Không thể tải trang web",
            message: "Đã xảy ra lỗi khi mở trang này (mã lỗi \(code)). Bạn có thể thử tải lại.",
            failingURLString: urlString,
            code: code
        )
    }

    public static func webProcessTerminatedError(url: URL?) -> TabLoadError {
        TabLoadError(
            title: "Trang web tạm ngừng hoạt động",
            message: "Hệ thống iOS đã giải phóng tiến trình trang để tiết kiệm bộ nhớ. Nhấn tải lại để tiếp tục.",
            failingURLString: url?.absoluteString,
            code: -1
        )
    }
}

public struct TabSnapshotMeta: Equatable, Sendable {
    public let id: UUID
    public let lastAccessedAt: Date
    public let hasURL: Bool

    public init(id: UUID, lastAccessedAt: Date, hasURL: Bool) {
        self.id = id
        self.lastAccessedAt = lastAccessedAt
        self.hasURL = hasURL
    }
}

/// Pure LRU memory governance policy for `WKWebView` tab lifecycle.
/// Keeps recently used tabs alive for instant zero-reload switching while bounding peak RAM
/// and reclaiming inactive renderers immediately under iOS memory warnings.
public struct TabMemoryPolicy: Equatable, Sendable {
    public let maxLiveWebViews: Int

    public init(maxLiveWebViews: Int = 6) {
        self.maxLiveWebViews = max(1, maxLiveWebViews)
    }

    /// Returns tab IDs whose live `WKWebView` should be suspended (preserving URL, title, and scroll offset).
    /// Guarantees the currently active tab is NEVER suspended.
    public func tabIDsToSuspend(
        tabs: [TabSnapshotMeta],
        activeTabID: UUID?,
        liveTabIDs: Set<UUID>,
        underMemoryPressure: Bool
    ) -> [UUID] {
        let inactiveLive = tabs.filter { tab in
            liveTabIDs.contains(tab.id) && tab.id != activeTabID
        }

        if underMemoryPressure {
            return inactiveLive.map(\.id)
        }

        let excessCount = liveTabIDs.count - maxLiveWebViews
        guard excessCount > 0 else { return [] }

        // Evict least-recently-used inactive tabs first.
        let sortedByOldest = inactiveLive.sorted { lhs, rhs in
            lhs.lastAccessedAt < rhs.lastAccessedAt
        }
        return Array(sortedByOldest.prefix(excessCount).map(\.id))
    }
}
