import Combine
import Foundation
import WebKit

public enum AdblockRuntimeStatus: Equatable {
    case compiling
    case active(ruleCount: Int)
    case disabled
    case failed(String)

    public var shortLabel: String {
        switch self {
        case .compiling:
            return "Đang tải quy tắc..."
        case .active(let count):
            return "Đang bật (\(count) quy tắc)"
        case .disabled:
            return "Đang tắt"
        case .failed:
            return "Lỗi áp dụng quy tắc"
        }
    }

    public var isEffectivelyActive: Bool {
        if case .active = self { return true }
        return false
    }
}

/// Manages compilation and consistent application of WebKit's native `WKContentRuleList`
/// across all active and newly created `WKWebView` instances.
@MainActor
public final class AdblockService: ObservableObject {
    @Published public private(set) var status: AdblockRuntimeStatus = .disabled
    @Published public private(set) var compiledRuleCount: Int = 0

    private var compiledRuleList: WKContentRuleList?
    private var isCompiling = false
    private var pendingCallbacks: [() -> Void] = []

    public init() {}

    /// Ensures the bundled `AdblockRules.json` is validated and compiled into a `WKContentRuleList`.
    public func prepareRules(enabled: Bool, completion: (() -> Void)? = nil) {
        guard enabled else {
            status = .disabled
            completion?()
            return
        }

        if let _ = compiledRuleList {
            status = .active(ruleCount: compiledRuleCount)
            completion?()
            return
        }

        if let completion {
            pendingCallbacks.append(completion)
        }
        guard !isCompiling else { return }

        isCompiling = true
        status = .compiling

        let rulesJSON: String
        do {
            rulesJSON = try AdblockRuleCatalog.loadBundledRulesJSON()
        } catch {
            finishCompilationFailure("Không thể đọc tệp quy tắc Adblock: \(error.localizedDescription)")
            return
        }

        let validation = AdblockRuleCatalog.validateRulesJSON(rulesJSON)
        guard validation.isValid else {
            let reason = validation.errors.first ?? "Cấu trúc quy tắc Adblock không hợp lệ."
            finishCompilationFailure(reason)
            return
        }

        let ruleCount = validation.ruleCount
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: AdblockRuleCatalog.ruleListIdentifier,
            encodedContentRuleList: rulesJSON
        ) { [weak self] ruleList, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isCompiling = false

                if let error {
                    self.finishCompilationFailure("WebKit không thể biên dịch Adblock: \(error.localizedDescription)")
                    return
                }

                guard let ruleList else {
                    self.finishCompilationFailure("Không nhận được bộ quy tắc WKContentRuleList từ hệ thống.")
                    return
                }

                self.compiledRuleList = ruleList
                self.compiledRuleCount = ruleCount
                self.status = .active(ruleCount: ruleCount)
                self.drainPendingCallbacks()
            }
        }
    }

    /// Applies or removes the compiled content rule list on a single `WKUserContentController`.
    public func apply(to controller: WKUserContentController, enabled: Bool) {
        controller.removeAllContentRuleLists()

        guard enabled else {
            return
        }

        if let compiledRuleList {
            controller.add(compiledRuleList)
            status = .active(ruleCount: compiledRuleCount)
        } else {
            prepareRules(enabled: true) { [weak self, weak controller] in
                guard let self, let controller, let ruleList = self.compiledRuleList else { return }
                controller.removeAllContentRuleLists()
                controller.add(ruleList)
            }
        }
    }

    /// Synchronizes Adblock state consistently across every open tab's `WKUserContentController`.
    /// `onApplied` runs only AFTER the rule list has actually been attached or detached.
    public func syncAll(
        controllers: [WKUserContentController],
        enabled: Bool,
        onApplied: (() -> Void)? = nil
    ) {
        if !enabled {
            for controller in controllers {
                controller.removeAllContentRuleLists()
            }
            status = .disabled
            onApplied?()
            return
        }

        prepareRules(enabled: true) { [weak self] in
            guard let self else { return }
            if let ruleList = self.compiledRuleList {
                for controller in controllers {
                    controller.removeAllContentRuleLists()
                    controller.add(ruleList)
                }
                self.status = .active(ruleCount: self.compiledRuleCount)
            }
            onApplied?()
        }
    }

    private func finishCompilationFailure(_ message: String) {
        isCompiling = false
        compiledRuleList = nil
        compiledRuleCount = 0
        status = .failed(message)
        drainPendingCallbacks()
    }

    private func drainPendingCallbacks() {
        let callbacks = pendingCallbacks
        pendingCallbacks.removeAll()
        for callback in callbacks {
            callback()
        }
    }
}
