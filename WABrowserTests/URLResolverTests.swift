import XCTest
@testable import WABrowser

final class URLResolverTests: XCTestCase {
    func testResolvesExplicitHTTPSAndHTTPURLs() {
        let httpsResult = URLResolver.resolve("https://vnexpress.net/thoi-su", searchEngine: .google)
        XCTAssertEqual(httpsResult, .url(URL(string: "https://vnexpress.net/thoi-su")!))

        let httpResult = URLResolver.resolve("http://example.com:8080/test", searchEngine: .google)
        XCTAssertEqual(httpResult, .url(URL(string: "http://example.com:8080/test")!))
    }

    func testResolvesBareDomainToHTTPS() {
        let res = URLResolver.resolve("apple.com", searchEngine: .google)
        XCTAssertEqual(res, .url(URL(string: "https://apple.com")!))

        let sub = URLResolver.resolve("m.vnexpress.net/tin-tuc?id=1", searchEngine: .google)
        XCTAssertEqual(sub, .url(URL(string: "https://m.vnexpress.net/tin-tuc?id=1")!))
    }

    func testResolvesLocalhostAndIPv4ToHTTP() {
        let local = URLResolver.resolve("localhost:3000/home", searchEngine: .google)
        XCTAssertEqual(local, .url(URL(string: "http://localhost:3000/home")!))

        let ipv4 = URLResolver.resolve("192.168.1.1", searchEngine: .google)
        XCTAssertEqual(ipv4, .url(URL(string: "http://192.168.1.1")!))
    }

    func testResolvesKeywordsToDefaultSearchEngine() {
        let googleRes = URLResolver.resolve("thời tiết hà nội", searchEngine: .google)
        guard case .search(let url, let query) = googleRes else {
            return XCTFail("Expected search result")
        }
        XCTAssertEqual(query, "thời tiết hà nội")
        XCTAssertEqual(url.host, "www.google.com")
        XCTAssertEqual(url.path, "/search")

        let singleWord = URLResolver.resolve("swiftui", searchEngine: .duckDuckGo)
        guard case .search(let ddgURL, _) = singleWord else {
            return XCTFail("Expected DuckDuckGo search result")
        }
        XCTAssertEqual(ddgURL.host, "duckduckgo.com")
    }

    func testRejectsEmptyAndDangerousSchemes() {
        if case .invalid = URLResolver.resolve("   ", searchEngine: .google) {
            // expected
        } else {
            XCTFail("Empty input should be invalid")
        }

        if case .invalid = URLResolver.resolve("javascript:alert(1)", searchEngine: .google) {
            // expected
        } else {
            XCTFail("javascript: scheme should be rejected")
        }

        if case .invalid = URLResolver.resolve("file:///etc/passwd", searchEngine: .google) {
            // expected
        } else {
            XCTFail("file:// scheme should be rejected")
        }
    }

    func testDisplayDomainStripsWWW() {
        let url = URL(string: "https://www.apple.com/iphone/")
        XCTAssertEqual(URLResolver.displayDomain(for: url), "apple.com")
        XCTAssertTrue(URLResolver.isSecureHTTPS(url))
        XCTAssertFalse(URLResolver.isSecureHTTPS(URL(string: "http://example.com")))
    }
}
