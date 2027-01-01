import SwiftUI
import UIKit

/// Non-interactive `UITextField` configured with `isSecureTextEntry = true` so iOS WindowServer
/// marks its internal canvas layer as hardware capture-protected (blanked in screenshots,
/// screen recordings, AirPlay mirroring, and App Switcher snapshots).
/// Kept attached to the view hierarchy with full-bounds text rects so iOS 16–26 maintains
/// hardware capture protection reliably without shrinking or swallowing touches.
final class CaptureProtectedTextField: UITextField {
    weak var forwardedContentView: UIView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isSecureTextEntry = true
        isUserInteractionEnabled = true
        backgroundColor = .clear
        borderStyle = .none
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var canBecomeFirstResponder: Bool { false }

    override func textRect(forBounds bounds: CGRect) -> CGRect { bounds }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { bounds }
    override func placeholderRect(forBounds bounds: CGRect) -> CGRect { bounds }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01, isUserInteractionEnabled, bounds.contains(point) else {
            return nil
        }
        if let content = forwardedContentView {
            let converted = convert(point, to: content)
            if let hit = content.hitTest(converted, with: event) {
                return hit
            }
        }
        return nil
    }

    var secureCanvasView: UIView? {
        subviews.first { String(describing: type(of: $0)).contains("Canvas") } ?? subviews.first
    }
}

/// Container `UIView` that reparents a child view into iOS's secure capture-protected canvas
/// when `isProtected == true`, while routing `hitTest(_:with:)` directly to the hosted child view
/// so taps, scrolling, zooming, and text inputs remain 100% responsive on iOS 16–26.
public final class SecureCanvasHostView: UIView {
    private var secureField: CaptureProtectedTextField?
    private weak var secureCanvas: UIView?
    private weak var hostedContentView: UIView?
    private var isProtected: Bool = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func mount(_ contentView: UIView, isProtected: Bool) {
        let protectionChanged = (self.isProtected != isProtected)
        let contentChanged = (self.hostedContentView !== contentView)
        guard protectionChanged || contentChanged || contentView.superview == nil else { return }

        self.isProtected = isProtected
        self.hostedContentView = contentView

        let targetContainer: UIView
        if isProtected {
            targetContainer = ensureSecureCanvas()
            secureField?.forwardedContentView = contentView
            secureField?.isHidden = false
            secureField?.isSecureTextEntry = true
        } else {
            secureField?.forwardedContentView = nil
            secureField?.isHidden = true
            targetContainer = self
        }

        if contentView.superview !== targetContainer {
            contentView.removeFromSuperview()
            contentView.translatesAutoresizingMaskIntoConstraints = false
            targetContainer.addSubview(contentView)
            NSLayoutConstraint.activate([
                contentView.leadingAnchor.constraint(equalTo: targetContainer.leadingAnchor),
                contentView.trailingAnchor.constraint(equalTo: targetContainer.trailingAnchor),
                contentView.topAnchor.constraint(equalTo: targetContainer.topAnchor),
                contentView.bottomAnchor.constraint(equalTo: targetContainer.bottomAnchor)
            ])
        }
    }

    public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01, isUserInteractionEnabled, bounds.contains(point) else {
            return nil
        }
        // Directly forward hit-testing to the hosted content view to prevent UITextField touch swallowing on iOS 17/18+.
        if let content = hostedContentView {
            let converted = convert(point, to: content)
            if let hit = content.hitTest(converted, with: event) {
                return hit
            }
        }
        return super.hitTest(point, with: event)
    }

    private func ensureSecureCanvas() -> UIView {
        if let canvas = secureCanvas, let field = secureField, field.superview === self {
            return canvas
        }

        let field = CaptureProtectedTextField(frame: bounds)
        field.translatesAutoresizingMaskIntoConstraints = false
        addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor),
            field.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.topAnchor.constraint(equalTo: topAnchor),
            field.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        field.layoutIfNeeded()
        self.secureField = field

        guard let canvas = field.secureCanvasView else {
            return self
        }

        canvas.isUserInteractionEnabled = true
        canvas.backgroundColor = .clear
        canvas.clipsToBounds = true
        self.secureCanvas = canvas
        return canvas
    }
}

/// SwiftUI wrapper that shields arbitrary SwiftUI content (Private Address Bar, Private New Tab,
/// Private Tab Switcher cards) from iOS screenshots and screen recordings when `isProtected == true`.
public struct SecureCaptureContainer<Content: View>: UIViewControllerRepresentable {
    public let isProtected: Bool
    public let content: Content

    public init(isProtected: Bool, @ViewBuilder content: () -> Content) {
        self.isProtected = isProtected
        self.content = content()
    }

    public func makeUIViewController(context: Context) -> SecureCaptureHostingViewController<Content> {
        SecureCaptureHostingViewController(rootView: content, isProtected: isProtected)
    }

    public func updateUIViewController(_ uiViewController: SecureCaptureHostingViewController<Content>, context: Context) {
        uiViewController.update(rootView: content, isProtected: isProtected)
    }
}

public final class SecureCaptureHostingViewController<Content: View>: UIViewController {
    private let secureHostView = SecureCanvasHostView()
    private let hostingController: UIHostingController<Content>
    private var isProtected: Bool

    init(rootView: Content, isProtected: Bool) {
        self.hostingController = UIHostingController(rootView: rootView)
        self.isProtected = isProtected
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
        view = secureHostView
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        hostingController.view.backgroundColor = .clear
        addChild(hostingController)
        secureHostView.mount(hostingController.view, isProtected: isProtected)
        hostingController.didMove(toParent: self)
    }

    func update(rootView: Content, isProtected: Bool) {
        hostingController.rootView = rootView
        if self.isProtected != isProtected {
            self.isProtected = isProtected
            secureHostView.mount(hostingController.view, isProtected: isProtected)
        }
    }
}

/// Active overlay displayed automatically if iOS reports live Screen Recording or AirPlay mirroring
/// while viewing Private (Incognito) mode.
public struct ScreenRecordingBlockedOverlayView: View {
    public let showReturnToNormalButton: Bool
    public let onReturnToNormal: () -> Void

    public var body: some View {
        VStack(spacing: 16) {
            Spacer()

            ZStack {
                Circle()
                    .fill(WATheme.privateBadgeFill)
                    .frame(width: 72, height: 72)

                Image(systemName: "video.slash.fill")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundColor(WATheme.privateAccent)
            }

            Text("Đã chặn quay màn hình")
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(.primary)

            Text("Nội dung trong tab ẩn danh được bảo vệ mặc định và tự động ẩn khi iPhone đang quay hoặc chia sẻ màn hình.")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 30)

            if showReturnToNormalButton {
                Button("Quay lại tab thường", action: onReturnToNormal)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(WATheme.accent)
                    .padding(.top, 6)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WATheme.primaryBackground.ignoresSafeArea())
    }
}
