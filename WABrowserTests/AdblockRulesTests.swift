import XCTest
import WebKit
@testable import WABrowser

final class AdblockRulesTests: XCTestCase {
    func testBundledAdblockRulesAreValidWebKitSchema() throws {
        let json = try AdblockRuleCatalog.loadBundledRulesJSON(bundle: Bundle(for: BrowserStore.self))
        let result = AdblockRuleCatalog.validateRulesJSON(json)
        XCTAssertTrue(result.isValid, "Validation errors: \(result.errors.joined(separator: "; "))")
        XCTAssertGreaterThanOrEqual(result.ruleCount, 50)
    }

    func testValidatorRejectsUnsupportedWebKitRegex() {
        let badJSON = """
        [
          {
            "trigger": { "url-filter": "^https?://example\\\\.com/(?=ads)" },
            "action": { "type": "block" }
          }
        ]
        """
        let result = AdblockRuleCatalog.validateRulesJSON(badJSON)
        XCTAssertFalse(result.isValid)
        XCTAssertFalse(result.errors.isEmpty)
    }

    @MainActor
    func testAdblockServiceCompilesRealWKContentRuleList() async {
        let service = AdblockService()
        let exp = expectation(description: "WKContentRuleList compiles cleanly")

        service.prepareRules(enabled: true) {
            exp.fulfill()
        }

        await fulfillment(of: [exp], timeout: 10.0)
        XCTAssertTrue(service.status.isEffectivelyActive, "Expected compiled WKContentRuleList, got: \(service.status)")
        XCTAssertGreaterThanOrEqual(service.compiledRuleCount, 50)
    }
}
