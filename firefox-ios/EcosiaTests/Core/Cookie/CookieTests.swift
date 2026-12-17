// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Ecosia
import XCTest
import WebKit

final class CookieTests: XCTestCase {

    var urlProvider: URLProvider = .production

    override func setUp() {
        super.setUp()
        try? FileManager.default.removeItem(at: FileManager.user)
        User.shared.aiFreeSearching = nil
        Cookie.setURLProvider(urlProvider)
        Cookie.resetReceivedCookieTypes()
    }

    override func tearDown() {
        super.tearDown()
        try? FileManager.default.removeItem(at: FileManager.user)
        Cookie.resetURLProvider()
    }

    // MARK: - Cookie Initialization Tests

    func testCookieInitFromHTTPCookie() {
        let validCookie = HTTPCookie(properties: [.name: "ECFG", .domain: ".ecosia.org", .path: "/", .value: "test"])!
        let invalidDomainCookie = HTTPCookie(properties: [.name: "ECFG", .domain: ".google.com", .path: "/", .value: "test"])!
        let invalidNameCookie = HTTPCookie(properties: [.name: "INVALID", .domain: ".ecosia.org", .path: "/", .value: "test"])!

        XCTAssertNotNil(Cookie(validCookie))
        XCTAssertEqual(Cookie(validCookie), .main)

        XCTAssertNil(Cookie(invalidDomainCookie))
        XCTAssertNil(Cookie(invalidNameCookie))
    }

    func testReceived_whenCookieDisappears_reportsItRemoved() {
        let cookieStore = MockHTTPCookieStore()
        let easc = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "session"])!
        let ecfg = HTTPCookie(properties: [.name: "ECFG", .domain: ".ecosia.org", .path: "/", .value: "a=1"])!
        Cookie.received([easc, ecfg], in: cookieStore)

        let removed = Cookie.received([ecfg], in: cookieStore)

        XCTAssertEqual(removed, [.authSession])
    }

    func testReceived_whenESIDDisappears_postsRemovalWhileEASCRemains() {
        let cookieStore = MockHTTPCookieStore()
        let easc = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "session"])!
        let esid = HTTPCookie(properties: [.name: "__Http-ESID", .domain: ".ecosia.org", .path: "/", .value: "session", .secure: true])!
        Cookie.received([easc, esid], in: cookieStore)
        let removalPosted = expectation(forNotification: .EcosiaAuthSessionCookieRemoved, object: nil)

        let removed = Cookie.received([easc], in: cookieStore)

        XCTAssertEqual(removed, [.sessionId])
        wait(for: [removalPosted], timeout: 1)
    }

    func testReceived_whenEASCAndESIDDisappearTogether_postsRemovalOnce() {
        let cookieStore = MockHTTPCookieStore()
        let easc = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "session"])!
        let esid = HTTPCookie(properties: [.name: "__Http-ESID", .domain: ".ecosia.org", .path: "/", .value: "session", .secure: true])!
        Cookie.received([easc, esid], in: cookieStore)
        var removalCount = 0
        let observer = NotificationCenter.default.addObserver(forName: .EcosiaAuthSessionCookieRemoved, object: nil, queue: nil) { _ in
            removalCount += 1
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        Cookie.received([], in: cookieStore)

        XCTAssertEqual(removalCount, 1)
    }

    func testReceived_onFirstCall_reportsNothingRemoved() {
        XCTAssertEqual(Cookie.received([], in: MockHTTPCookieStore()), [])
    }

    func testReceived_withRepeatedCallsAfterRemoval_reportsRemovalOnce() {
        let cookieStore = MockHTTPCookieStore()
        let easc = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "session"])!
        Cookie.received([easc], in: cookieStore)

        let firstRemoval = Cookie.received([], in: cookieStore)
        let secondRemoval = Cookie.received([], in: cookieStore)

        XCTAssertEqual(firstRemoval, [.authSession])
        XCTAssertEqual(secondRemoval, [])
    }

    func testReceived_withExpiredCookieStillListed_reportsItRemoved() {
        let cookieStore = MockHTTPCookieStore()
        let live = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "session",
                                           .expires: Date().addingTimeInterval(3600)])!
        let expired = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "session",
                                              .expires: Date().addingTimeInterval(-10)])!
        Cookie.received([live], in: cookieStore)

        XCTAssertEqual(Cookie.received([expired], in: cookieStore), [.authSession])
    }

    func testReceived_whenOnlyAnotherEnvironmentsCookieRemains_reportsItRemoved() {
        let cookieStore = MockHTTPCookieStore()
        let current = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia.org", .path: "/", .value: "current"])!
        let otherEnvironment = HTTPCookie(properties: [.name: "EASC", .domain: ".ecosia-staging.xyz", .path: "/", .value: "other"])!
        Cookie.received([current, otherEnvironment], in: cookieStore)

        XCTAssertEqual(Cookie.received([otherEnvironment], in: cookieStore), [.authSession])
    }

    func testCookieInitFromString() {
        XCTAssertEqual(Cookie("ECFG"), .main)
        XCTAssertEqual(Cookie("ECCC"), .consent)
        XCTAssertEqual(Cookie("ECUNL"), .unleash)
        XCTAssertEqual(Cookie("ECAIO"), .aiOverviews)
        XCTAssertEqual(Cookie("ECNOAI"), .aiFreeSearching)
        XCTAssertNil(Cookie("INVALID"))
    }

    func testCookieName() {
        XCTAssertEqual(Cookie.main.name, "ECFG")
        XCTAssertEqual(Cookie.consent.name, "ECCC")
        XCTAssertEqual(Cookie.unleash.name, "ECUNL")
        XCTAssertEqual(Cookie.aiOverviews.name, "ECAIO")
        XCTAssertEqual(Cookie.aiFreeSearching.name, "ECNOAI")
    }

    // MARK: - Cookie Processing Tests

    func testReceivedCookiesProcessing() {
        // Setup initial state
        User.shared.searchCount = 0
        User.shared.cookieConsentValue = nil

        let cookies = [
            HTTPCookie(properties: [.name: "ECFG", .domain: ".ecosia.org", .path: "/", .value: "t=100:cid=test-user"])!,
            HTTPCookie(properties: [.name: "ECCC", .domain: ".ecosia.org", .path: "/", .value: "eampg"])!,
            HTTPCookie(properties: [.name: "ECUNL", .domain: ".ecosia.org", .path: "/", .value: "test-unleash-id"])!,
            HTTPCookie(properties: [.name: "ECAIO", .domain: ".ecosia.org", .path: "/", .value: "enabled"])!
        ]

        Cookie.received(cookies, in: MockHTTPCookieStore())

        // Verify effects through public observable state
        XCTAssertEqual(User.shared.searchCount, 100)
        XCTAssertEqual(User.shared.id, "test-user")
        XCTAssertEqual(User.shared.cookieConsentValue, "eampg")
    }

    func testReceivedCookiesIgnoresInvalidDomain() {
        User.shared.searchCount = 5

        let invalidDomainCookies = [
            HTTPCookie(properties: [.name: "ECFG", .domain: ".google.com", .path: "/", .value: "t=9999"])!,
            HTTPCookie(properties: [.name: "ECCC", .domain: ".bing.com", .path: "/", .value: "invalid"])!
        ]

        Cookie.received(invalidDomainCookies, in: MockHTTPCookieStore())

        // State should remain unchanged
        XCTAssertEqual(User.shared.searchCount, 5)
    }

    func testReceivedCookiesIgnoresInvalidNames() {
        User.shared.searchCount = 5

        let invalidNameCookies = [
            HTTPCookie(properties: [.name: "UNKNOWN", .domain: ".ecosia.org", .path: "/", .value: "t=9999"])!,
            HTTPCookie(properties: [.name: "INVALID", .domain: ".ecosia.org", .path: "/", .value: "test"])!
        ]

        Cookie.received(invalidNameCookies, in: MockHTTPCookieStore())

        // State should remain unchanged
        XCTAssertEqual(User.shared.searchCount, 5)
    }

    // MARK: - Cookie Creation Tests

    func testMakeRequiredCookies() async {
        // Setup prerequisites
        _ = try? await Unleash.start(appVersion: "1.0.0")
        User.shared.cookieConsentValue = "eampg"

        let standardCookies = Cookie.makeRequiredCookies(isPrivate: false)
        let privateCookies = Cookie.makeRequiredCookies(isPrivate: true)

        // Verify all expected cookie types are present
        let expectedCookieNames = [Cookie.main.name, Cookie.consent.name, Cookie.unleash.name, Cookie.aiOverviews.name]

        for cookieName in expectedCookieNames {
            XCTAssertTrue(standardCookies.contains { $0.name == cookieName }, "Standard cookies missing \(cookieName)")
            XCTAssertTrue(privateCookies.contains { $0.name == cookieName }, "Private cookies missing \(cookieName)")
        }

        // Verify domains are correct
        for cookie in standardCookies + privateCookies {
            XCTAssertEqual(cookie.domain, ".ecosia.org")
        }

        XCTAssertFalse(standardCookies.contains { $0.name == Cookie.aiFreeSearching.name },
                       "ECNOAI must be omitted until the user explicitly sets AI-free searching")
        XCTAssertFalse(privateCookies.contains { $0.name == Cookie.aiFreeSearching.name },
                       "ECNOAI must be omitted until the user explicitly sets AI-free searching")
    }

    func testMakeSearchSettingsObserverCookies() async {
        // Setup prerequisites
        _ = try? await Unleash.start(appVersion: "1.0.0")
        User.shared.cookieConsentValue = "eampg"

        let standardCookies = Cookie.makeSearchSettingsObserverCookies(isPrivate: false)
        let privateCookies = Cookie.makeSearchSettingsObserverCookies(isPrivate: true)

        // Should only contain main and aiOverviews cookies (ECNOAI omitted on default)
        let expectedCookieNames = [Cookie.main.name, Cookie.aiOverviews.name]
        let unexpectedCookieNames = [Cookie.consent.name, Cookie.unleash.name, Cookie.aiFreeSearching.name]

        for cookieName in expectedCookieNames {
            XCTAssertTrue(standardCookies.contains { $0.name == cookieName }, "Standard search settings cookies missing \(cookieName)")
            XCTAssertTrue(privateCookies.contains { $0.name == cookieName }, "Private search settings cookies missing \(cookieName)")
        }

        for cookieName in unexpectedCookieNames {
            XCTAssertFalse(standardCookies.contains { $0.name == cookieName }, "Standard search settings cookies should not contain \(cookieName)")
            XCTAssertFalse(privateCookies.contains { $0.name == cookieName }, "Private search settings cookies should not contain \(cookieName)")
        }

        // Verify domains are correct
        for cookie in standardCookies + privateCookies {
            XCTAssertEqual(cookie.domain, ".ecosia.org")
        }
    }
}

// MARK: - Helper Methods
extension CookieTests {

    /// Helper method to parse main cookie value into dictionary
    private func parseMainCookieValue(_ value: String) -> [String: String] {
        return value.components(separatedBy: ":").map { $0.components(separatedBy: "=") }.reduce(into: [String: String]()) {
            guard $1.count == 2 else { return }
            $0[$1[0]] = $1[1]
        }
    }
}
