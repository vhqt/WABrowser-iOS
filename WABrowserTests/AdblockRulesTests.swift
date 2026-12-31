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
        let badLookaheadJSON = """
        [
          {
            "trigger": { "url-filter": "^https?://example\\\\.com/(?=ads)" },
            "action": { "type": "block" }
          }
        ]
        """
        XCTAssertFalse(AdblockRuleCatalog.validateRulesJSON(badLookaheadJSON).isValid)

        let badDisjunctionJSON = """
        [
          {
            "trigger": { "url-filter": "^https?://(a|b)\\\\.example\\\\.com/" },
            "action": { "type": "block" }
          }
        ]
        """
        XCTAssertFalse(AdblockRuleCatalog.validateRulesJSON(badDisjunctionJSON).isValid)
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
