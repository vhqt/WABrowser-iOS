import XCTest
@testable import WABrowser

final class TabMemoryPolicyTests: XCTestCase {
    func testNeverSuspendsActiveTabAndEvictsOldestOverLimit() {
        let policy = TabMemoryPolicy(maxLiveWebViews: 3)
        let now = Date()
        let id1 = UUID()
        let id2 = UUID()
        let id3 = UUID()
        let id4 = UUID()
        let id5 = UUID()

        let tabs = [
            TabSnapshotMeta(id: id1, lastAccessedAt: now.addingTimeInterval(-500), hasURL: true),
            TabSnapshotMeta(id: id2, lastAccessedAt: now.addingTimeInterval(-300), hasURL: true),
            TabSnapshotMeta(id: id3, lastAccessedAt: now.addingTimeInterval(-100), hasURL: true),
            TabSnapshotMeta(id: id4, lastAccessedAt: now.addingTimeInterval(-10), hasURL: true),
            TabSnapshotMeta(id: id5, lastAccessedAt: now.addingTimeInterval(-600), hasURL: true)
        ]

        // Make the oldest tab (`id5`) active; policy must NEVER suspend it.
        let toSuspend = policy.tabIDsToSuspend(
            tabs: tabs,
            activeTabID: id5,
            liveTabIDs: Set([id1, id2, id3, id4, id5]),
            underMemoryPressure: false
        )

        XCTAssertEqual(toSuspend, [id1, id2])
        XCTAssertFalse(toSuspend.contains(id5))
    }

    func testSuspendsAllInactiveTabsUnderMemoryPressure() {
        let policy = TabMemoryPolicy(maxLiveWebViews: 6)
        let now = Date()
        let activeID = UUID()
        let bg1 = UUID()
        let bg2 = UUID()

        let tabs = [
            TabSnapshotMeta(id: activeID, lastAccessedAt: now, hasURL: true),
            TabSnapshotMeta(id: bg1, lastAccessedAt: now.addingTimeInterval(-20), hasURL: true),
            TabSnapshotMeta(id: bg2, lastAccessedAt: now.addingTimeInterval(-40), hasURL: true)
        ]

        let toSuspend = policy.tabIDsToSuspend(
            tabs: tabs,
            activeTabID: activeID,
            liveTabIDs: Set([activeID, bg1, bg2]),
            underMemoryPressure: true
        )

        XCTAssertEqual(Set(toSuspend), Set([bg1, bg2]))
        XCTAssertFalse(toSuspend.contains(activeID))
    }

    func testWebErrorFormatterIgnoresBenignCancelAndFormatsOffline() {
        XCTAssertNil(WebErrorFormatter.format(domain: NSURLErrorDomain, code: NSURLErrorCancelled, failingURL: nil))

        let offline = WebErrorFormatter.format(
            domain: NSURLErrorDomain,
            code: NSURLErrorNotConnectedToInternet,
            failingURL: URL(string: "https://example.com")
        )
        XCTAssertNotNil(offline)
        XCTAssertEqual(offline?.title, "Không có kết nối Internet")

        let tls = WebErrorFormatter.format(
            domain: NSURLErrorDomain,
            code: NSURLErrorServerCertificateUntrusted,
            failingURL: URL(string: "https://badssl.com")
        )
        XCTAssertEqual(tls?.title, "Kết nối không an toàn")
    }
}
