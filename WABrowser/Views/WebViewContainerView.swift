import SwiftUI
import UIKit
import WebKit

/// Hosts the active tab's live `WKWebView` inside SwiftUI without ever recreating or reloading
/// the underlying WebView instance during SwiftUI state updates.
public struct WebViewContainerView: UIViewRepresentable {
    public let webView: WKWebView

    public init(webView: WKWebView) {
        self.webView = webView
    }

    public func makeUIView(context: Context) -> WebViewHostUIView {
        let host = WebViewHostUIView()
        host.attach(webView)
        return host
    }

    public func updateUIView(_ uiView: WebViewHostUIView, context: Context) {
        uiView.attach(webView)
    }
}

public final class WebViewHostUIView: UIView {
    private weak var hostedWebView: WKWebView?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func attach(_ webView: WKWebView) {
        if hostedWebView === webView && webView.superview === self {
            return
        }

        // Detach any previously hosted WebView (do NOT destroy it; BrowserStore owns its lifecycle).
        for subview in subviews where subview !== webView {
            subview.removeFromSuperview()
        }

        if webView.superview !== self {
            webView.removeFromSuperview()
            webView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(webView)
            NSLayoutConstraint.activate([
                webView.leadingAnchor.constraint(equalTo: leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: trailingAnchor),
                webView.topAnchor.constraint(equalTo: topAnchor),
                webView.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }

        hostedWebView = webView
    }
}
