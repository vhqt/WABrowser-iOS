import XCTest
@testable import WABrowser

final class BrowserStoreTests: XCTestCase {
    @MainActor
    func testMultiTabLifecycleAndCloseAllCreatesFreshNewTab() {
        let suiteName = "com.vhqt.WABrowser.storetests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            return XCTFail("Failed to allocate isolated UserDefaults suite")
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let storage = BrowserSettingsStorage(defaults: defaults)
        let store = BrowserStore(settingsStorage: storage, memoryPolicy: TabMemoryPolicy(maxLiveWebViews: 2))

        XCTAssertEqual(store.tabCount, 1)
        XCTAssertTrue(store.activeTab.isNewTab)

        let firstTabID = store.activeTabID
        store.submitAddressBarInput("https://example.com")
        XCTAssertEqual(store.activeTab.url?.absoluteString, "https://example.com")
        XCTAssertNotNil(store.activeTab.webController)

        // Create 2nd tab without losing 1st tab
        store.createNewTab(select: true)
        XCTAssertEqual(store.tabCount, 2)
        XCTAssertNotEqual(store.activeTabID, firstTabID)
        XCTAssertTrue(store.activeTab.isNewTab)

        // Switch back to 1st tab — its WKWebView stays alive without reloading
        let firstControllerBefore = store.tabs.first(where: { $0.id == firstTabID })?.webController
        store.selectTab(firstTabID)
        let firstControllerAfter = store.activeTab.webController
        XCTAssertTrue(firstControllerBefore === firstControllerAfter)

        // Close all tabs leaves 1 fresh New Tab
        store.closeAllTabs()
        XCTAssertEqual(store.tabCount, 1)
        XCTAssertTrue(store.activeTab.isNewTab)
        XCTAssertNil(store.activeTab.webController)
    }

    @MainActor
    func testAdblockTogglePersistsAcrossStoreInstances() {
        let suiteName = "com.vhqt.WABrowser.storetests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            return XCTFail("Failed to allocate isolated UserDefaults suite")
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let storage1 = BrowserSettingsStorage(defaults: defaults)
        let store1 = BrowserStore(settingsStorage: storage1)
        XCTAssertTrue(store1.adblockEnabled)

        store1.setAdblockEnabled(false)
        XCTAssertFalse(store1.adblockEnabled)

        let storage2 = BrowserSettingsStorage(defaults: defaults)
        let store2 = BrowserStore(settingsStorage: storage2)
        XCTAssertFalse(store2.adblockEnabled)
    }
}
