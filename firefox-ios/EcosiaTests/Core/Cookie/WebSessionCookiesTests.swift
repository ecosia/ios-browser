// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class WebSessionCookiesTests: XCTestCase {

    private let urlProvider = EcosiaEnvironment.current.urlProvider

    override func setUp() {
        super.setUp()
        Cookie.resetURLProvider()
    }

    override func tearDown() {
        Cookie.resetURLProvider()
        super.tearDown()
    }

    func testState_reportsWhichCookiesArePresent() {
        XCTAssertEqual(WebSessionCookies(in: [makeCookie("EASC"), makeCookie("__Http-ESID")]).state, "both")
        XCTAssertEqual(WebSessionCookies(in: [makeCookie("EASC")]).state, "easc")
        XCTAssertEqual(WebSessionCookies(in: [makeCookie("__Http-ESID")]).state, "esid")
        XCTAssertEqual(WebSessionCookies(in: [makeCookie("ECFG")]).state, "none")
    }

    func testIsPresent_withEitherCookie_isTrue() {
        XCTAssertTrue(WebSessionCookies(in: [makeCookie("EASC")]).isPresent)
        XCTAssertTrue(WebSessionCookies(in: [makeCookie("__Http-ESID")]).isPresent)
        XCTAssertFalse(WebSessionCookies(in: []).isPresent)
    }

    func testInit_ignoresOtherEnvironmentsCookies() {
        let cookies = [makeCookie("EASC", value: "other", domain: ".other.example"),
                       makeCookie("__Http-ESID", value: "other", domain: ".other.example"),
                       makeCookie("EASC", value: "current")]

        let webSession = WebSessionCookies(in: cookies)

        XCTAssertEqual(webSession.authSession?.value, "current")
        XCTAssertNil(webSession.sessionId)
    }

    func testInit_ignoresExpiredCookies() {
        let expired = Date().addingTimeInterval(-10)

        XCTAssertFalse(WebSessionCookies(in: [makeCookie("EASC", expires: expired),
                                              makeCookie("__Http-ESID", expires: expired)]).isPresent)
    }

    func testIsSignedInSince_withEASC_isTrueWhateverTheESID() {
        let cookies = WebSessionCookies(in: [makeCookie("EASC"), makeCookie("__Http-ESID", value: "old")])

        XCTAssertTrue(cookies.isSignedIn(since: "old"))
    }

    func testIsSignedInSince_withOnlyESID_needsADifferentValue() {
        let cookies = WebSessionCookies(in: [makeCookie("__Http-ESID", value: "current")])

        XCTAssertTrue(cookies.isSignedIn(since: nil))
        XCTAssertTrue(cookies.isSignedIn(since: "old"))
        XCTAssertFalse(cookies.isSignedIn(since: "current"))
    }

    func testIsSignedInSince_withoutCookies_isFalse() {
        XCTAssertFalse(WebSessionCookies(in: []).isSignedIn(since: nil))
        XCTAssertFalse(WebSessionCookies(in: []).isSignedIn(since: "old"))
    }

    private func makeCookie(_ name: String,
                            value: String = "session",
                            domain: String? = nil,
                            expires: Date = Date().addingTimeInterval(3600)) -> HTTPCookie {
        HTTPCookie(properties: [.name: name, .value: value, .domain: domain ?? ".\(urlProvider.domain)",
                                .path: "/", .secure: true, .expires: expires])!
    }
}
