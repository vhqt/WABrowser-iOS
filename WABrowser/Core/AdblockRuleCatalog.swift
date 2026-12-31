import Foundation

public struct AdblockRuleTrigger: Codable, Equatable, Sendable {
    public let urlFilter: String
    public let loadType: [String]?
    public let resourceType: [String]?
    public let ifDomain: [String]?
    public let unlessDomain: [String]?

    enum CodingKeys: String, CodingKey {
        case urlFilter = "url-filter"
        case loadType = "load-type"
        case resourceType = "resource-type"
        case ifDomain = "if-domain"
        case unlessDomain = "unless-domain"
    }
}

public struct AdblockRuleAction: Codable, Equatable, Sendable {
    public let type: String
    public let selector: String?
}

public struct AdblockRule: Codable, Equatable, Sendable {
    public let trigger: AdblockRuleTrigger
    public let action: AdblockRuleAction
}

public struct AdblockValidationResult: Equatable, Sendable {
    public let isValid: Bool
    public let ruleCount: Int
    public let errors: [String]
}

public enum AdblockRuleCatalog {
    public static let ruleListIdentifier = "com.vhqt.WABrowser.adblock.rules.v1"
    public static let resourceFileName = "AdblockRules"
    public static let resourceFileExtension = "json"

    private static let allowedActionTypes: Set<String> = [
        "block",
        "block-cookies",
        "css-display-none",
        "ignore-previous-rules",
        "make-https"
    ]

    private static let allowedLoadTypes: Set<String> = [
        "first-party",
        "third-party"
    ]

    private static let allowedResourceTypes: Set<String> = [
        "document",
        "image",
        "style-sheet",
        "script",
        "font",
        "raw",
        "svg-document",
        "media",
        "popup",
        "ping",
        "fetch",
        "websocket"
    ]

    public static let limitationsNote =
        "Adblock sử dụng WKContentRuleList tích hợp sẵn của Apple WebKit để chặn các mạng quảng cáo và trình theo dõi phổ biến với mức tiêu thụ tài nguyên rất thấp. Do giới hạn kỹ thuật của WKContentRuleList trên iOS, một số quảng cáo tải cùng tên miền gốc (first-party) hoặc quảng cáo trong luồng video có thể không bị chặn hoàn toàn."

    public static func loadBundledRulesJSON(bundle: Bundle = .main) throws -> String {
        guard let url = bundle.url(forResource: resourceFileName, withExtension: resourceFileExtension) else {
            throw NSError(
                domain: "com.vhqt.WABrowser.adblock",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy tệp quy tắc AdblockRules.json trong gói ứng dụng."]
            )
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Validates a WebKit Content Blocker JSON string against Apple's WKContentRuleList schema
    /// and strict ASCII regex subset constraints.
    public static func validateRulesJSON(_ jsonString: String) -> AdblockValidationResult {
        guard let data = jsonString.data(using: .utf8) else {
            return AdblockValidationResult(isValid: false, ruleCount: 0, errors: ["Không thể mã hóa UTF-8."])
        }

        let rules: [AdblockRule]
        do {
            rules = try JSONDecoder().decode([AdblockRule].self, from: data)
        } catch {
            return AdblockValidationResult(
                isValid: false,
                ruleCount: 0,
                errors: ["JSON quy tắc Adblock không hợp lệ: \(error.localizedDescription)"]
            )
        }

        guard !rules.isEmpty else {
            return AdblockValidationResult(isValid: false, ruleCount: 0, errors: ["Danh sách quy tắc Adblock trống."])
        }

        var errors: [String] = []
        for (idx, rule) in rules.enumerated() {
            let filter = rule.trigger.urlFilter
            if filter.isEmpty {
                errors.append("Rule #\(idx): url-filter trống.")
            }
            if !filter.allSatisfy({ $0.isASCII }) {
                errors.append("Rule #\(idx): url-filter chứa ký tự không phải ASCII.")
            }
            if containsUnsupportedWebKitRegexFeature(filter) {
                errors.append("Rule #\(idx): url-filter chứa cú pháp regex không được WKContentRuleList hỗ trợ (\(filter)).")
            }
            if rule.trigger.ifDomain != nil && rule.trigger.unlessDomain != nil {
                errors.append("Rule #\(idx): không thể kết hợp if-domain và unless-domain trong cùng trigger.")
            }
            if let loadTypes = rule.trigger.loadType {
                for lt in loadTypes where !allowedLoadTypes.contains(lt) {
                    errors.append("Rule #\(idx): load-type không hợp lệ '\(lt)'.")
                }
            }
            if let resTypes = rule.trigger.resourceType {
                for rt in resTypes where !allowedResourceTypes.contains(rt) {
                    errors.append("Rule #\(idx): resource-type không hợp lệ '\(rt)'.")
                }
            }
            if !allowedActionTypes.contains(rule.action.type) {
                errors.append("Rule #\(idx): action.type không hợp lệ '\(rule.action.type)'.")
            }
            if rule.action.type == "css-display-none" {
                let sel = rule.action.selector?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if sel.isEmpty {
                    errors.append("Rule #\(idx): css-display-none thiếu selector.")
                }
            }
        }

        return AdblockValidationResult(isValid: errors.isEmpty, ruleCount: rules.count, errors: errors)
    }

    private static func containsUnsupportedWebKitRegexFeature(_ pattern: String) -> Bool {
        // WebKit Content Blocker DFA regex subset forbids disjunctions (`|`), lookarounds,
        // backreferences, shorthand classes, and `{m,n}` quantifiers.
        let forbiddenTokens = ["(?=", "(?!", "(?<=", "(?<!", "\\1", "\\2", "\\d", "\\w", "\\s"]
        for token in forbiddenTokens {
            if pattern.contains(token) {
                return true
            }
        }
        // Check for unescaped `{`, `}`, or `|` (disjunctions are not supported by WKContentRuleList).
        var escaped = false
        for ch in pattern {
            if escaped {
                escaped = false
                continue
            }
            if ch == "\\" {
                escaped = true
                continue
            }
            if ch == "{" || ch == "}" || ch == "|" {
                return true
            }
        }
        return false
    }
}
