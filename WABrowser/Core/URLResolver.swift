import Foundation

public enum SearchEngine: String, CaseIterable, Identifiable, Codable, Sendable {
    case google
    case duckDuckGo
    case bing
    case yahoo

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .google: return "Google"
        case .duckDuckGo: return "DuckDuckGo"
        case .bing: return "Bing"
        case .yahoo: return "Yahoo"
        }
    }

    public func searchURL(for query: String) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var components = URLComponents()
        components.scheme = "https"

        switch self {
        case .google:
            components.host = "www.google.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        case .duckDuckGo:
            components.host = "duckduckgo.com"
            components.path = "/"
            components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        case .bing:
            components.host = "www.bing.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        case .yahoo:
            components.host = "search.yahoo.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "p", value: trimmed)]
        }

        return components.url
    }
}

public enum AddressInputResult: Equatable, Sendable {
    case url(URL)
    case search(URL, query: String)
    case invalid(reason: String)
}

public enum URLResolver {
    private static let blockedInputSchemes: Set<String> = [
        "javascript",
        "file",
        "data",
        "blob",
        "vbscript",
        "about"
    ]

    public static func resolve(_ rawInput: String, searchEngine: SearchEngine) -> AddressInputResult {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .invalid(reason: "Vui lòng nhập địa chỉ web hoặc từ khóa tìm kiếm.")
        }

        // Reject unsafe or local schemes typed directly into the address bar.
        if let schemePrefix = extractLeadingScheme(from: trimmed) {
            let lowerScheme = schemePrefix.lowercased()
            if blockedInputSchemes.contains(lowerScheme) {
                return .invalid(reason: "Địa chỉ sử dụng giao thức không được hỗ trợ vì lý do bảo mật.")
            }

            if lowerScheme == "http" || lowerScheme == "https" {
                if let parsed = parseWebURL(trimmed) {
                    return .url(parsed)
                }
                return .invalid(reason: "Địa chỉ web không hợp lệ. Vui lòng kiểm tra lại định dạng URL.")
            }
        }

        // Any input containing whitespace is a search query.
        if trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) != nil {
            if let searchURL = searchEngine.searchURL(for: trimmed) {
                return .search(searchURL, query: trimmed)
            }
            return .invalid(reason: "Không thể tạo truy vấn tìm kiếm hợp lệ.")
        }

        // Check if input looks like localhost, IPv4, or a domain name.
        if looksLikeLocalHostOrIPv4(trimmed) {
            if let parsed = parseWebURL("http://\(trimmed)") {
                return .url(parsed)
            }
        }

        if looksLikeDomain(trimmed) {
            if let parsed = parseWebURL("https://\(trimmed)") {
                return .url(parsed)
            }
        }

        // Fall back to search query.
        if let searchURL = searchEngine.searchURL(for: trimmed) {
            return .search(searchURL, query: trimmed)
        }

        return .invalid(reason: "Không thể xử lý nội dung đã nhập.")
    }

    public static func displayDomain(for url: URL?) -> String {
        guard let url else { return "" }
        if let host = url.host, !host.isEmpty {
            if host.lowercased().hasPrefix("www.") && host.count > 4 {
                return String(host.dropFirst(4))
            }
            return host
        }
        return url.absoluteString
    }

    public static func isSecureHTTPS(_ url: URL?) -> Bool {
        url?.scheme?.lowercased() == "https"
    }

    public static func isAllowedNavigationURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https" || scheme == "about"
    }

    public static func isExternalHandoffScheme(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "tel" || scheme == "mailto" || scheme == "sms"
    }

    // MARK: - Private Helpers

    private static func extractLeadingScheme(from text: String) -> String? {
        guard let colonIndex = text.firstIndex(of: ":") else { return nil }
        let prefix = String(text[..<colonIndex])
        guard !prefix.isEmpty else { return nil }
        // A valid scheme starts with ASCII letter and contains only letters, digits, '+', '-', '.'.
        guard let first = prefix.first, first.isASCII && first.isLetter else { return nil }
        let validSchemeChars = prefix.allSatisfy { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || ch == "+" || ch == "-" || ch == ".")
        }
        guard validSchemeChars else { return nil }

        // Distinguish `host:port` (e.g. `localhost:8080` or `example.com:443`) from `scheme:rest`.
        let afterColon = text[text.index(after: colonIndex)...]
        if let portCandidate = afterColon.split(separator: "/", maxSplits: 1).first,
           !portCandidate.isEmpty,
           portCandidate.allSatisfy({ $0.isASCII && $0.isNumber }) {
            return nil
        }

        // Distinguish `scheme://...` or known single-colon schemes (`javascript:`, `mailto:`, `data:`, `about:`).
        if afterColon.hasPrefix("//") || blockedInputSchemes.contains(prefix.lowercased()) {
            return prefix
        }
        return nil
    }

    private static func parseWebURL(_ candidate: String) -> URL? {
        if let direct = URL(string: candidate),
           let scheme = direct.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           let host = direct.host, !host.isEmpty {
            return direct
        }
        if let encoded = candidate.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
           let direct = URL(string: encoded),
           let scheme = direct.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           let host = direct.host, !host.isEmpty {
            return direct
        }
        return nil
    }

    private static func extractHostPart(from text: String) -> String {
        var hostPart = text
        if let slashIdx = hostPart.firstIndex(of: "/") {
            hostPart = String(hostPart[..<slashIdx])
        }
        if let queryIdx = hostPart.firstIndex(of: "?") {
            hostPart = String(hostPart[..<queryIdx])
        }
        if let hashIdx = hostPart.firstIndex(of: "#") {
            hostPart = String(hostPart[..<hashIdx])
        }
        if let colonIdx = hostPart.lastIndex(of: ":") {
            let portPart = hostPart[hostPart.index(after: colonIdx)...]
            if !portPart.isEmpty && portPart.allSatisfy({ $0.isASCII && $0.isNumber }) {
                hostPart = String(hostPart[..<colonIdx])
            }
        }
        return hostPart
    }

    private static func looksLikeLocalHostOrIPv4(_ text: String) -> Bool {
        let host = extractHostPart(from: text).lowercased()
        if host == "localhost" {
            return true
        }
        let octets = host.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4 else { return false }
        return octets.allSatisfy { part in
            guard let num = Int(part), num >= 0, num <= 255, String(num) == part else {
                return false
            }
            return true
        }
    }

    private static func looksLikeDomain(_ text: String) -> Bool {
        let host = extractHostPart(from: text)
        guard !host.isEmpty,
              host.contains("."),
              !host.hasPrefix("."),
              !host.hasSuffix("."),
              !host.contains("..") else {
            return false
        }

        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2 else { return false }

        // Every label must be valid DNS characters (no punctuation like ?, @, +, etc.).
        for label in labels {
            guard !label.isEmpty, label.count <= 63,
                  !label.hasPrefix("-"), !label.hasSuffix("-") else {
                return false
            }
            let validChars = label.allSatisfy { ch in
                ch.isLetter || ch.isNumber || ch == "-"
            }
            if !validChars { return false }
        }

        // Top-level domain must be at least 2 ASCII letters (or xn-- punycode).
        guard let tld = labels.last else { return false }
        let tldString = String(tld).lowercased()
        if tldString.hasPrefix("xn--") && tldString.count >= 6 {
            return true
        }
        return tldString.count >= 2 && tldString.count <= 24 && tldString.allSatisfy { $0.isASCII && $0.isLetter }
    }
}
