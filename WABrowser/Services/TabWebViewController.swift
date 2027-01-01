import Foundation
import UIKit
import WebKit

public enum JavaScriptDialogKind {
    case alert(message: String, completion: () -> Void)
    case confirm(message: String, completion: (Bool) -> Void)
    case prompt(message: String, defaultText: String?, completion: (String?) -> Void)
}

public struct JavaScriptDialogRequest: Identifiable {
    public let id = UUID()
    public let hostTitle: String
    public let kind: JavaScriptDialogKind
}

/// Guarantees a WebKit JavaScript dialog completion handler is called at most once
/// and always invoked on deinit if dismissed unexpectedly (preventing WebKit runtime exceptions).
private final class OnceBox<Value> {
    private var handler: ((Value) -> Void)?
    private let fallback: Value

    init(fallback: Value, _ handler: @escaping (Value) -> Void) {
        self.fallback = fallback
        self.handler = handler
    }

    func complete(_ value: Value) {
        guard let h = handler else { return }
        handler = nil
        h(value)
    }

    deinit {
        if let h = handler {
            handler = nil
            h(fallback)
        }
    }
}

/// Manages a single live `WKWebView` instance for a browser tab.
/// Designed for zero retain cycles, clean teardown on tab close or memory pressure,
/// scroll position preservation, and native iPhone browsing ergonomics.
@MainActor
public final class TabWebViewController: NSObject, WKNavigationDelegate, WKUIDelegate {
    public let webView: WKWebView
    public let isPrivate: Bool

    public var onStateChanged: (() -> Void)?
    public var onLoadError: ((TabLoadError?) -> Void)?
    public var onOpenInNewTab: ((URL) -> Void)?
    public var onCopyLink: ((URL) -> Void)?
    public var onJavaScriptDialog: ((JavaScriptDialogRequest) -> Void)?
    public var onWebContentProcessTerminated: (() -> Void)?

    private var observations: [NSKeyValueObservation] = []
    private var pendingScrollRestoreY: CGFloat?
    private var isTornDown = false

    public init(
        adblockService: AdblockService,
        adblockEnabled: Bool,
        websiteDataStore: WKWebsiteDataStore = .default(),
        isPrivate: Bool = false
    ) {
        let config = WKWebViewConfiguration()
        // Normal tabs use `.default()`; Private tabs use an ephemeral `.nonPersistent()` data store.
        config.websiteDataStore = websiteDataStore
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        let userContentController = WKUserContentController()
        config.userContentController = userContentController
        adblockService.apply(to: userContentController, enabled: adblockEnabled)

        let view = WKWebView(frame: .zero, configuration: config)
        view.allowsBackForwardNavigationGestures = true
        view.allowsLinkPreview = true
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.keyboardDismissMode = .onDrag

        self.webView = view
        self.isPrivate = isPrivate
        super.init()

        view.navigationDelegate = self
        view.uiDelegate = self
        setupObservations()
    }

    deinit {
        observations.forEach { $0.invalidate() }
        observations.removeAll()
    }

    public var userContentController: WKUserContentController {
        webView.configuration.userContentController
    }

    public var currentURL: URL? { webView.url }
    public var currentTitle: String { webView.title ?? "" }
    public var isLoading: Bool { webView.isLoading }
    public var estimatedProgress: Double { webView.estimatedProgress }
    public var canGoBack: Bool { webView.canGoBack }
    public var canGoForward: Bool { webView.canGoForward }

    public func currentScrollOffsetY() -> Double {
        max(0, Double(webView.scrollView.contentOffset.y))
    }

    public func load(url: URL, restoreScrollOffsetY: Double? = nil) {
        guard !isTornDown else { return }
        if let y = restoreScrollOffsetY, y > 1 {
            pendingScrollRestoreY = CGFloat(y)
        } else {
            pendingScrollRestoreY = nil
        }
        onLoadError?(nil)
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        webView.load(request)
    }

    public func reload() {
        guard !isTornDown else { return }
        onLoadError?(nil)
        if webView.url != nil {
            webView.reload()
        }
    }

    public func stopLoading() {
        guard !isTornDown else { return }
        webView.stopLoading()
    }

    public func goBack() {
        guard !isTornDown, webView.canGoBack else { return }
        onLoadError?(nil)
        webView.goBack()
    }

    public func goForward() {
        guard !isTornDown, webView.canGoForward else { return }
        onLoadError?(nil)
        webView.goForward()
    }

    public func setMediaSuspended(_ suspended: Bool) {
        guard !isTornDown else { return }
        webView.setAllMediaPlaybackSuspended(suspended, completionHandler: nil)
    }

    /// Captures a lightweight downscaled thumbnail for the Tab Switcher card.
    public func captureThumbnail(completion: @escaping (UIImage?) -> Void) {
        guard !isTornDown, webView.bounds.width > 20, webView.bounds.height > 20 else {
            completion(nil)
            return
        }
        let snapshotConfig = WKSnapshotConfiguration()
        snapshotConfig.snapshotWidth = NSNumber(value: 260)
        snapshotConfig.afterScreenUpdates = false
        webView.takeSnapshot(with: snapshotConfig) { image, _ in
            Task { @MainActor in
                completion(image)
            }
        }
    }

    /// Deterministically releases KVO observers, delegates, media, and WebKit resources.
    public func teardown() {
        guard !isTornDown else { return }
        isTornDown = true
        observations.forEach { $0.invalidate() }
        observations.removeAll()
        webView.stopLoading()
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.configuration.userContentController.removeAllContentRuleLists()
        webView.removeFromSuperview()
        onStateChanged = nil
        onLoadError = nil
        onOpenInNewTab = nil
        onCopyLink = nil
        onJavaScriptDialog = nil
        onWebContentProcessTerminated = nil
    }

    // MARK: - KVO Observations

    private func setupObservations() {
        observations = [
            webView.observe(\.url, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.onStateChanged?() }
            },
            webView.observe(\.title, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.onStateChanged?() }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.onStateChanged?() }
            },
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.onStateChanged?() }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.onStateChanged?() }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.onStateChanged?() }
            }
        ]
    }

    // MARK: - WKNavigationDelegate

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        if URLResolver.isAllowedNavigationURL(url) {
            // If a link targets a new window (`target="_blank"`), handle cleanly without losing the current page.
            if navigationAction.targetFrame == nil {
                if navigationAction.navigationType == .linkActivated {
                    onOpenInNewTab?(url)
                } else {
                    webView.load(navigationAction.request)
                }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
            return
        }

        // Safely hand off `tel:`, `mailto:`, `sms:` only on explicit user link taps.
        if URLResolver.isExternalHandoffScheme(url),
           navigationAction.navigationType == .linkActivated {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        // Block unexpected or unsafe custom URL schemes from silently hijacking navigation.
        decisionHandler(.cancel)
    }

    public func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        onLoadError?(nil)
        onStateChanged?()
    }

    public func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        onLoadError?(nil)
        onStateChanged?()
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        onLoadError?(nil)
        restorePendingScrollPositionIfNeeded()
        onStateChanged?()
    }

    public func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    public func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        onWebContentProcessTerminated?()
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        let failingURL = (nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL) ?? webView.url
        if let formatted = WebErrorFormatter.format(
            domain: nsError.domain,
            code: nsError.code,
            failingURL: failingURL
        ) {
            onLoadError?(formatted)
        }
        onStateChanged?()
    }

    private func restorePendingScrollPositionIfNeeded() {
        guard let targetY = pendingScrollRestoreY else { return }
        pendingScrollRestoreY = nil

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, !self.isTornDown else { return }
            let scrollView = self.webView.scrollView
            let maxOffsetY = max(0, scrollView.contentSize.height - scrollView.bounds.height)
            let clampedY = min(targetY, maxOffsetY > 0 ? maxOffsetY : targetY)
            scrollView.setContentOffset(CGPoint(x: 0, y: clampedY), animated: false)
        }
    }

    // MARK: - WKUIDelegate

    public func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // Curb unwanted automatic popups: only honor genuine user-initiated link clicks with valid HTTP(S) URLs.
        if navigationAction.targetFrame == nil,
           let url = navigationAction.request.url,
           URLResolver.isAllowedNavigationURL(url),
           url.scheme?.lowercased() != "about" {
            if navigationAction.navigationType == .linkActivated {
                onOpenInNewTab?(url)
            } else {
                // Non-link script requests stay contained in the current tab only if safe, avoiding phantom tabs.
                webView.load(navigationAction.request)
            }
        }
        return nil
    }

    public func webView(
        _ webView: WKWebView,
        contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo,
        completionHandler: @escaping (UIContextMenuConfiguration?) -> Void
    ) {
        guard let linkURL = elementInfo.linkURL,
              URLResolver.isAllowedNavigationURL(linkURL),
              linkURL.scheme?.lowercased() != "about" else {
            completionHandler(nil)
            return
        }

        let newTabTitle = isPrivate ? "Mở trong tab ẩn danh mới" : "Mở trong tab mới"
        let config = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let openNewTab = UIAction(
                title: newTabTitle,
                image: UIImage(systemName: "plus.square.on.square")
            ) { [weak self] _ in
                self?.onOpenInNewTab?(linkURL)
            }

            let openHere = UIAction(
                title: "Mở trong tab hiện tại",
                image: UIImage(systemName: "safari")
            ) { [weak self] _ in
                self?.load(url: linkURL)
            }

            let copyLink = UIAction(
                title: "Sao chép liên kết",
                image: UIImage(systemName: "doc.on.doc")
            ) { [weak self] _ in
                UIPasteboard.general.url = linkURL
                self?.onCopyLink?(linkURL)
            }

            return UIMenu(
                title: URLResolver.displayDomain(for: linkURL),
                children: [openNewTab, openHere, copyLink]
            )
        }
        completionHandler(config)
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let onJavaScriptDialog else {
            completionHandler()
            return
        }
        let host = frame.request.url.map { URLResolver.displayDomain(for: $0) } ?? "Trang web"
        let once = OnceBox<Void>(fallback: ()) { _ in completionHandler() }
        onJavaScriptDialog(
            JavaScriptDialogRequest(
                hostTitle: host,
                kind: .alert(message: message, completion: { once.complete(()) })
            )
        )
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let onJavaScriptDialog else {
            completionHandler(false)
            return
        }
        let host = frame.request.url.map { URLResolver.displayDomain(for: $0) } ?? "Trang web"
        let once = OnceBox<Bool>(fallback: false, completionHandler)
        onJavaScriptDialog(
            JavaScriptDialogRequest(
                hostTitle: host,
                kind: .confirm(message: message, completion: { once.complete($0) })
            )
        )
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        guard let onJavaScriptDialog else {
            completionHandler(nil)
            return
        }
        let host = frame.request.url.map { URLResolver.displayDomain(for: $0) } ?? "Trang web"
        let once = OnceBox<String?>(fallback: nil, completionHandler)
        onJavaScriptDialog(
            JavaScriptDialogRequest(
                hostTitle: host,
                kind: .prompt(message: prompt, defaultText: defaultText, completion: { once.complete($0) })
            )
        )
    }
}
