import XCTest
@testable import WABrowser

final class PrivateModeTests: XCTestCase {
    func testPrivateLockStateMachineAutoLocksOnExitAndBackground() {
        var sm = PrivateLockStateMachine()
        XCTAssertFalse(sm.isLocked)

        // No private tabs open -> exiting does not lock
        sm.handleExitPrivateMode(hasPrivateTabs: false, lockEnabled: true)
        XCTAssertFalse(sm.shouldProtectPrivateContent(hasPrivateTabs: false, lockEnabled: true))

        // Private tabs open -> exiting private mode immediately locks
        sm.handleExitPrivateMode(hasPrivateTabs: true, lockEnabled: true)
        XCTAssertTrue(sm.isLocked)
        XCTAssertTrue(sm.shouldProtectPrivateContent(hasPrivateTabs: true, lockEnabled: true))

        // Unlocking clears lock
        sm.handleAuthenticationSucceeded()
        XCTAssertFalse(sm.isLocked)

        // Moving to background immediately locks again
        sm.handleAppWillResignOrBackground(hasPrivateTabs: true, lockEnabled: true)
        XCTAssertTrue(sm.isLocked)

        // Closing all private tabs clears lock
        sm.handleAllPrivateTabsClosed()
        XCTAssertFalse(sm.isLocked)
    }

    func testPrivatePasscodeValidatorEnforcesDigitsAndLength() {
        XCTAssertNil(PrivatePasscodeValidator.validate("1234"))
        XCTAssertNil(PrivatePasscodeValidator.validate("09876543"))
        XCTAssertNotNil(PrivatePasscodeValidator.validate("123"))
        XCTAssertNotNil(PrivatePasscodeValidator.validate("123456789"))
        XCTAssertNotNil(PrivatePasscodeValidator.validate("12ab"))
    }

    @MainActor
    func testUnlimitedPrivateTabsIndividualCloseAndAutoLockOnExit() {
        let suiteName = "com.vhqt.WABrowser.privatetests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            return XCTFail("Failed to allocate isolated UserDefaults suite")
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let storage = BrowserSettingsStorage(defaults: defaults)
        let store = BrowserStore(settingsStorage: storage)
        let initialNormalID = store.activeTabID

        // Open 5 private tabs freely
        for _ in 0..<5 {
            store.createNewPrivateTab(select: true)
        }
        XCTAssertEqual(store.privateTabCount, 5)
        XCTAssertEqual(store.activeSpace, .privateMode)
        XCTAssertFalse(store.isPrivateContentLocked)

        // Close individual private tab #2 — remaining 4 stay open
        let secondPrivateID = store.privateTabs[1].id
        store.closeTab(secondPrivateID)
        XCTAssertEqual(store.privateTabCount, 4)
        XCTAssertFalse(store.privateTabs.contains(where: { $0.id == secondPrivateID }))

        // Exit private mode by selecting a normal tab -> auto-locks private section immediately!
        store.selectTab(initialNormalID)
        XCTAssertEqual(store.activeSpace, .normal)
        XCTAssertTrue(store.isPrivateContentLocked)

        // Also test closing an individual normal tab when multiple normal tabs exist
        store.createNewNormalTab(select: true)
        let secondNormalID = store.activeTabID
        XCTAssertEqual(store.tabCount, 2)
        store.closeTab(secondNormalID)
        XCTAssertEqual(store.tabCount, 1)
        XCTAssertEqual(store.activeTabID, initialNormalID)

        // Closing all private tabs resets lock state cleanly
        store.closeAllPrivateTabs()
        XCTAssertEqual(store.privateTabCount, 0)
        XCTAssertFalse(store.isPrivateContentLocked)
    }

    @MainActor
    func testBackgroundingAppAutoLocksOpenPrivateTabs() {
        let suiteName = "com.vhqt.WABrowser.bgtests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            return XCTFail("Failed to allocate isolated UserDefaults suite")
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let storage = BrowserSettingsStorage(defaults: defaults)
        let store = BrowserStore(settingsStorage: storage)
        store.createNewPrivateTab(select: true)
        XCTAssertFalse(store.isViewingLockedPrivateTab)

        store.handleScenePhaseChange(.inactive)
        XCTAssertTrue(store.isPrivateContentLocked)
        XCTAssertTrue(store.isViewingLockedPrivateTab)

        // Returning to normal browsing escapes the lock screen safely while keeping private tabs locked
        store.returnToNormalBrowsing()
        XCTAssertEqual(store.activeSpace, .normal)
        XCTAssertTrue(store.isPrivateContentLocked)
    }
}
