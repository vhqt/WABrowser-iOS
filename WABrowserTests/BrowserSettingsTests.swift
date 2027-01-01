import XCTest
@testable import WABrowser

final class BrowserSettingsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.vhqt.WABrowser.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testDefaultsOnFirstLaunch() {
        let storage = BrowserSettingsStorage(defaults: defaults)
        XCTAssertTrue(storage.adblockEnabled, "Adblock must default to enabled on first launch")
        XCTAssertEqual(storage.searchEngine, .google)
        XCTAssertEqual(storage.appearanceMode, .system)
    }

    func testPersistsOnlyAllowedSettingsWithoutHistoryOrLockDisableKey() {
        let storage1 = BrowserSettingsStorage(defaults: defaults)
        storage1.adblockEnabled = false
        storage1.searchEngine = .duckDuckGo
        storage1.appearanceMode = .dark

        let storage2 = BrowserSettingsStorage(defaults: defaults)
        XCTAssertFalse(storage2.adblockEnabled)
        XCTAssertEqual(storage2.searchEngine, .duckDuckGo)
        XCTAssertEqual(storage2.appearanceMode, .dark)

        // Verify strictly only the 3 expected setting keys exist (no history, bookmarks, or private-lock disable toggle).
        let persistedKeys = Set(defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("wabrowser.") })
        XCTAssertEqual(
            persistedKeys,
            [
                BrowserSettingsStorage.Keys.adblockEnabled,
                BrowserSettingsStorage.Keys.searchEngine,
                BrowserSettingsStorage.Keys.appearanceMode
            ]
        )
    }
}
