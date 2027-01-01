import Foundation

public enum AppearanceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "Theo hệ thống"
        case .light: return "Sáng"
        case .dark: return "Tối"
        }
    }
}

public struct AppVersionInfo: Equatable, Sendable {
    public let shortVersion: String
    public let buildNumber: String

    public var formatted: String {
        "\(shortVersion) (\(buildNumber))"
    }

    public static func current(bundle: Bundle = .main) -> AppVersionInfo {
        let short = (bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let build = (bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return AppVersionInfo(
            shortVersion: (short?.isEmpty == false) ? short! : "1.0.0",
            buildNumber: (build?.isEmpty == false) ? build! : "1"
        )
    }
}

/// Lightweight preference persistence.
/// Strictly stores ONLY app preferences (Adblock on/off, default search engine, appearance mode, private lock on/off).
/// Never stores browsing history, visited URLs, bookmarks, or user accounts.
public final class BrowserSettingsStorage {
    public enum Keys {
        public static let adblockEnabled = "wabrowser.settings.adblockEnabled"
        public static let searchEngine = "wabrowser.settings.searchEngine"
        public static let appearanceMode = "wabrowser.settings.appearanceMode"
        public static let privateLockEnabled = "wabrowser.settings.privateLockEnabled"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Adblock is enabled by default on first launch.
    public var adblockEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.adblockEnabled) == nil {
                return true
            }
            return defaults.bool(forKey: Keys.adblockEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.adblockEnabled)
        }
    }

    public var searchEngine: SearchEngine {
        get {
            guard let raw = defaults.string(forKey: Keys.searchEngine),
                  let engine = SearchEngine(rawValue: raw) else {
                return .google
            }
            return engine
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.searchEngine)
        }
    }

    public var appearanceMode: AppearanceMode {
        get {
            guard let raw = defaults.string(forKey: Keys.appearanceMode),
                  let mode = AppearanceMode(rawValue: raw) else {
                return .system
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.appearanceMode)
        }
    }

    /// Auto-lock Private (Incognito) tabs with Face ID / Touch ID / Passcode when exiting. Enabled by default.
    public var privateLockEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.privateLockEnabled) == nil {
                return true
            }
            return defaults.bool(forKey: Keys.privateLockEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.privateLockEnabled)
        }
    }
}
