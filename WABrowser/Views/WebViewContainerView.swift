import SwiftUI
import UIKit
import WebKit

/// Hosts the active tab's live `WKWebView` inside SwiftUI without recreating or reloading
/// the underlying WebView instance during SwiftUI state updates.
/// When `isProtected == true` (Private tabs), automatically embeds the `WKWebView` inside
/// iOS's hardware capture-protected canvas (`SecureCanvasHostView`) to block screenshots & recordings.
public struct WebViewContainerView: UIViewRepresentable {
    public let webView: WKWebView
    public let isProtected: Bool

    public init(webView: WKWebView, isProtected: Bool = false) {
        self.webView = webView
        self.isProtected = isProtected
    }

    public func makeUIView(context: Context) -> WebViewHostUIView {
        let host = WebViewHostUIView()
        host.attach(webView, isProtected: isProtected)
        return host
    }

    public func updateUIView(_ uiView: WebViewHostUIView, context: Context) {
        uiView.attach(webView, isProtected: isProtected)
    }
}

public final class WebViewHostUIView: UIView {
    private let secureHost = SecureCanvasHostView()
    private weak var hostedWebView: WKWebView?
    private var currentProtected: Bool = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        secureHost.translatesAutoresizingMaskIntoConstraints = false
        addSubview(secureHost)
        NSLayoutConstraint.activate([
            secureHost.leadingAnchor.constraint(equalTo: leadingAnchor),
            secureHost.trailingAnchor.constraint(equalTo: trailingAnchor),
            secureHost.topAnchor.constraint(equalTo: topAnchor),
            secureHost.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func attach(_ webView: WKWebView, isProtected: Bool) {
        if hostedWebView === webView && currentProtected == isProtected && webView.superview != nil {
            return
        }

        if let previous = hostedWebView, previous !== webView {
            previous.removeFromSuperview()
        }

        hostedWebView = webView
        currentProtected = isProtected
        secureHost.mount(webView, isProtected: isProtected)
    }
}
