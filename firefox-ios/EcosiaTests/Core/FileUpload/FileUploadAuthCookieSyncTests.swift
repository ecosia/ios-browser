// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class FileUploadAuthCookieSyncTests: XCTestCase {

    private let storage = HTTPCookieStorage.shared
    private let urlProvider = EcosiaEnvironment.current.urlProvider

    override func setUp() {
        super.setUp()
        Cookie.resetURLProvider()
        AuthSessionCookieHandler.clearFromSharedStorage()
    }

    override func tearDown() {
        AuthSessionCookieHandler.clearFromSharedStorage()
        super.tearDown()
    }

    func testSync_withOnlyESID_returnsAndMirrorsIt() async {
        let cookieStore = MockHTTPCookieStore()
        await cookieStore.setCookie(makeCookie("__Http-ESID", value: "esid"))

        let synced = await FileUploadAuthCookieSync.syncWebSessionCookiesToSharedStorage(cookieStore: cookieStore)

        XCTAssertEqual(synced.state, "esid")
        XCTAssertEqual(mirroredSessionCookies, ["__Http-ESID": "esid"])
    }

    func testSync_withBothCookies_returnsAndMirrorsBoth() async {
        let cookieStore = MockHTTPCookieStore()
        await cookieStore.setCookie(makeCookie("EASC", value: "easc"))
        await cookieStore.setCookie(makeCookie("__Http-ESID", value: "esid"))

        let synced = await FileUploadAuthCookieSync.syncWebSessionCookiesToSharedStorage(cookieStore: cookieStore)

        XCTAssertEqual(synced.state, "both")
        XCTAssertEqual(mirroredSessionCookies, ["EASC": "easc", "__Http-ESID": "esid"])
    }

    func testSync_dropsTheMirrorOfACookieTheWebNoLongerHas() async {
        storage.setCookie(makeCookie("EASC", value: "dead"))
        let cookieStore = MockHTTPCookieStore()
        await cookieStore.setCookie(makeCookie("__Http-ESID", value: "esid"))

        _ = await FileUploadAuthCookieSync.syncWebSessionCookiesToSharedStorage(cookieStore: cookieStore)

        XCTAssertEqual(mirroredSessionCookies, ["__Http-ESID": "esid"])
    }

    func testSync_withoutWebCookies_fallsBackToSharedStorage() async {
        storage.setCookie(makeCookie("EASC", value: "mirrored"))

        let synced = await FileUploadAuthCookieSync.syncWebSessionCookiesToSharedStorage(cookieStore: MockHTTPCookieStore())

        XCTAssertEqual(synced.authSession?.value, "mirrored")
    }

    private var mirroredSessionCookies: [String: String] {
        let sessionCookies = (storage.cookies ?? []).filter { ["EASC", "__Http-ESID"].contains($0.name) }
        return Dictionary(sessionCookies.map { ($0.name, $0.value) }, uniquingKeysWith: { $1 })
    }

    private func makeCookie(_ name: String, value: String) -> HTTPCookie {
        HTTPCookie(properties: [.name: name, .value: value, .domain: ".\(urlProvider.domain)", .path: "/",
                                .secure: true, .expires: Date().addingTimeInterval(3600)])!
    }
}
