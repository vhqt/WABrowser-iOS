import SwiftUI
import UIKit

/// Native `UITextField` wrapper for the unified Omnibox.
/// Automatically selects all current text on focus so the user can immediately type a new URL or search query,
/// while natively supporting iOS Copy/Paste/Cut and `.webSearch` + `.go` keyboard behavior.
public struct OmniboxTextField: UIViewRepresentable {
    @Binding public var text: String
    @Binding public var isFocused: Bool
    public let placeholder: String
    public let onSubmit: (String) -> Void
    public let onCancel: () -> Void

    public init(
        text: Binding<String>,
        isFocused: Binding<Bool>,
        placeholder: String,
        onSubmit: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._text = text
        self._isFocused = isFocused
        self.placeholder = placeholder
        self.onSubmit = onSubmit
        self.onCancel = onCancel
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    public func makeUIView(context: Context) -> UITextField {
        let field = UITextField(frame: .zero)
        field.delegate = context.coordinator
        field.placeholder = placeholder
        field.font = UIFont.systemFont(ofSize: 15, weight: .regular)
        field.textColor = .label
        field.tintColor = UIColor(named: "AccentColor") ?? .systemBlue
        field.keyboardType = .webSearch
        field.returnKeyType = .go
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.clearButtonMode = .whileEditing
        field.enablesReturnKeyAutomatically = false
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.textDidChange(_:)),
            for: .editingChanged
        )
        return field
    }

    public func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self

        if uiView.text != text {
            uiView.text = text
        }

        if isFocused && !uiView.isFirstResponder {
            DispatchQueue.main.async {
                uiView.becomeFirstResponder()
            }
        } else if !isFocused && uiView.isFirstResponder {
            uiView.resignFirstResponder()
        }
    }

    public final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: OmniboxTextField

        init(parent: OmniboxTextField) {
            self.parent = parent
        }

        @objc func textDidChange(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }

        public func textFieldDidBeginEditing(_ textField: UITextField) {
            // Select all current text so typing immediately replaces the existing URL.
            DispatchQueue.main.async {
                textField.selectAll(nil)
            }
        }

        public func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            let value = textField.text ?? ""
            textField.resignFirstResponder()
            parent.isFocused = false
            parent.onSubmit(value)
            return true
        }

        public func textFieldDidEndEditing(_ textField: UITextField) {
            if parent.isFocused {
                DispatchQueue.main.async {
                    self.parent.isFocused = false
                    self.parent.onCancel()
                }
            }
        }
    }
}
