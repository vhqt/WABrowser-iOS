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
        XCTAssertTrue(storage.privateLockEnabled, "Private auto-lock must default to enabled")
        XCTAssertEqual(storage.searchEngine, .google)
        XCTAssertEqual(storage.appearanceMode, .system)
    }

    func testPersistsSettingsAcrossInstancesWithoutStoringHistory() {
        let storage1 = BrowserSettingsStorage(defaults: defaults)
        storage1.adblockEnabled = false
        storage1.searchEngine = .duckDuckGo
        storage1.appearanceMode = .dark
        storage1.privateLockEnabled = false

        let storage2 = BrowserSettingsStorage(defaults: defaults)
        XCTAssertFalse(storage2.adblockEnabled)
        XCTAssertEqual(storage2.searchEngine, .duckDuckGo)
        XCTAssertEqual(storage2.appearanceMode, .dark)
        XCTAssertFalse(storage2.privateLockEnabled)

        // Verify strictly only the 4 expected setting keys exist (no history/bookmark keys).
        let persistedKeys = Set(defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("wabrowser.") })
        XCTAssertEqual(
            persistedKeys,
            [
                BrowserSettingsStorage.Keys.adblockEnabled,
                BrowserSettingsStorage.Keys.searchEngine,
                BrowserSettingsStorage.Keys.appearanceMode,
                BrowserSettingsStorage.Keys.privateLockEnabled
            ]
        )
    }
}
