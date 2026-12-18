// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import WebKit
import XCTest
@testable import Client
@testable import Ecosia
// swiftlint:disable implicitly_unwrapped_optional

@MainActor
final class EcosiaAuthFlowTests: XCTestCase {

    private let cookieStore = WKWebsiteDataStore.default().httpCookieStore
    private let urlProvider = EcosiaEnvironment.current.urlProvider
    private var tabManager: TabAutoCloseTestMockTabManager!
    private var browserViewController: BrowserViewController!
    private var auth0Provider: WebSessionClearingAuth0Provider!
    private var authService: EcosiaAuthenticationService!

    override func setUp() async throws {
        try await super.setUp()
        Cookie.resetURLProvider()
        InvisibleTabAutoCloseManager.shared.cleanupAllObservers()
        InvisibleTabManager.shared.clearAllInvisibleTabs()
        tabManager = TabAutoCloseTestMockTabManager()
        DependencyHelperMock().bootstrapDependencies(injectedTabManager: tabManager)
        browserViewController = BrowserViewController(profile: makeProfile(), tabManager: tabManager)
        auth0Provider = WebSessionClearingAuth0Provider()
        authService = EcosiaAuthenticationService(auth0Provider: auth0Provider)
        authService.skipUserInfoFetch = true
        await deleteSessionCookies()
    }

    override func tearDown() async throws {
        await deleteSessionCookies()
        InvisibleTabAutoCloseManager.shared.cleanupAllObservers()
        InvisibleTabManager.shared.clearAllInvisibleTabs()
        authService = nil
        auth0Provider = nil
        browserViewController = nil
        tabManager = nil
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    // MARK: - Logout

    func testLogout_keepsWebSessionUntilTheWebSignOutRan() async throws {
        try await logInNatively()
        await setCookie("EASC", value: "easc")
        await setCookie("__Http-ESID", value: "esid")

        let logout = Task { _ = await makeFlow(.logout).startLogout() }
        let tab = try await openedTab()

        XCTAssertFalse(authService.isLoggedIn)
        let state = await WebSessionCookies.current().state
        XCTAssertEqual(state, "both")
        XCTAssertEqual(auth0Provider.clearSessionCallCount, 0)

        TabEvent.post(.didClose, for: tab)
        await logout.value
    }

    func testLogout_whenWebSignOutLeavesCookies_deletesThemLocally() async throws {
        try await logInNatively()
        await setCookie("EASC", value: "easc")
        await setCookie("__Http-ESID", value: "esid")

        let logout = Task { _ = await makeFlow(.logout).startLogout() }
        let tab = try await openedTab()
        TabEvent.post(.didClose, for: tab)
        await logout.value

        let state = await WebSessionCookies.current().state
        XCTAssertEqual(state, "none")
    }

    func testLogout_withLateAuthStateChange_keepsTheSignOutTabOpen() async throws {
        try await logInNatively()

        let logout = Task { _ = await makeFlow(.logout).startLogout() }
        let tab = try await openedTab()
        NotificationCenter.default.post(name: .EcosiaAuthStateChanged, object: nil)
        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertTrue(tabManager.tabs.contains(tab))

        TabEvent.post(.didClose, for: tab)
        await logout.value
    }

    // MARK: - Login

    func testLogin_whenWebSetsOnlyESID_staysLoggedIn() async throws {
        let success = try await logIn { await self.setCookie("__Http-ESID", value: "new") }

        XCTAssertTrue(success)
        XCTAssertTrue(authService.isLoggedIn)
    }

    func testLogin_whenWebSetsOnlyEASC_staysLoggedIn() async throws {
        let success = try await logIn { await self.setCookie("EASC", value: "new") }

        XCTAssertTrue(success)
        XCTAssertTrue(authService.isLoggedIn)
    }

    func testLogin_clearsEASCButLeavesESIDForTheWebSignIn() async throws {
        await setCookie("EASC", value: "old")
        await setCookie("__Http-ESID", value: "old")
        var stateDuringTransfer: String?

        _ = try await logIn {
            stateDuringTransfer = await WebSessionCookies.current().state
            await self.setCookie("__Http-ESID", value: "new")
        }

        XCTAssertEqual(stateDuringTransfer, "esid")
    }

    func testLogin_whenWebLandsWithoutSession_logsOutNatively() async throws {
        let success = try await logIn {}

        XCTAssertFalse(success)
        XCTAssertFalse(authService.isLoggedIn)
    }

    func testLogin_whenWebKeepsThePreviousESID_signsOutNativelyAndOnWeb() async throws {
        await setCookie("__Http-ESID", value: "old")

        let success = try await logIn(expectingWebSignOut: true) {}

        XCTAssertFalse(success)
        XCTAssertFalse(authService.isLoggedIn)
        let state = await WebSessionCookies.current().state
        XCTAssertEqual(state, "none")
    }

    // MARK: - Helpers

    private func makeFlow(_ type: EcosiaAuthFlow.FlowType) -> EcosiaAuthFlow {
        EcosiaAuthFlow(type: type, authService: authService, browserViewController: browserViewController)
    }

    private func logInNatively() async throws {
        try await authService.login()
        // Let the login's own state change go out before a tab observes it
        try await Task.sleep(nanoseconds: 100_000_000)
    }

    /// Runs a login whose transfer tab lands on the web root after `webSignIn` acted as the web.
    private func logIn(expectingWebSignOut: Bool = false, webSignIn: () async -> Void) async throws -> Bool {
        var success: Bool?
        let login = Task {
            _ = await makeFlow(.login).startLogin(delayedCompletion: 0.1, onFlowCompleted: { success = $0 })
        }
        let tab = try await openedTab()
        await webSignIn()
        TabEvent.post(.didChangeURL(urlProvider.root), for: tab)
        try await waitUntil { !self.tabManager.tabs.contains(tab) }
        TabEvent.post(.didClose, for: tab)

        if expectingWebSignOut {
            TabEvent.post(.didClose, for: try await openedTab())
        }
        await login.value
        return try XCTUnwrap(success)
    }

    private func openedTab() async throws -> Client.Tab {
        try await waitUntil { !InvisibleTabAutoCloseManager.shared.trackedTabUUIDs.isEmpty }
        return try XCTUnwrap(tabManager.tabs.last)
    }

    private func setCookie(_ name: String, value: String) async {
        let cookie = HTTPCookie(properties: [.name: name, .value: value, .domain: ".\(urlProvider.domain)", .path: "/",
                                             .secure: true, HTTPCookiePropertyKey("HttpOnly"): true,
                                             .expires: Date().addingTimeInterval(3600)])!
        await (cookieStore as CookieStoreProtocol).setCookie(cookie)
    }

    private func deleteSessionCookies() async {
        for cookie in await WebSessionCookies.current().all {
            await cookieStore.deleteCookie(cookie)
        }
    }

    private func waitUntil(timeout: TimeInterval = 5.0, _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else {
                XCTFail("Condition not met within \(timeout)s")
                return
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}

/// Clears the web session the way the real provider does.
private final class WebSessionClearingAuth0Provider: MockAuth0Provider, @unchecked Sendable {
    override func clearSession() async throws {
        try await super.clearSession()
        try await NativeToWebSSOAuth0Provider(settings: settings, credentialsManager: credentialsManager).clearSession()
    }
}
// swiftlint:enable implicitly_unwrapped_optional
