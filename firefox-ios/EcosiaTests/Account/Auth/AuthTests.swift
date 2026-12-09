// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import Auth0
@testable import Ecosia
import WebKit
// swiftlint:disable implicitly_unwrapped_optional

@MainActor
final class AuthTests: XCTestCase {

    var auth: EcosiaAuthenticationService!
    var mockProvider: MockAuth0Provider!

    override func setUp() {
        super.setUp()
        mockProvider = MockAuth0Provider()
        auth = EcosiaAuthenticationService(auth0Provider: mockProvider)
        auth.skipUserInfoFetch = true
    }

    override func tearDown() {
        mockProvider?.reset()
        mockProvider = nil
        auth = nil
        super.tearDown()
    }

    // MARK: - Initialization Tests

    func testInit_withDefaultProvider_createsAuthInstance() {
        // Arrange
        // Act
        let auth = EcosiaAuthenticationService()

        // Assert
        XCTAssertNotNil(auth)
        XCTAssertNotNil(auth.auth0Provider)
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertFalse(auth.hasOptedOutOfChatThreads)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testInit_withCustomProvider_usesProvidedProvider() {
        // Arrange
        let customProvider = MockAuth0Provider()

        // Act
        let auth = EcosiaAuthenticationService(auth0Provider: customProvider)

        // Assert
        XCTAssertNotNil(auth)
        XCTAssertTrue(auth.auth0Provider is MockAuth0Provider)
    }

    // MARK: - Login Tests

    func testLogin_withSuccessfulAuth_storesCredentialsAndUpdatesState() async {
        // Arrange
        let expectedCredentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: "test-id-token",
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = expectedCredentials

        // Act
        do {
            let accountOrigin = try await auth.login()
            // Default mock ID token doesn't contain the custom claim, so it defaults to existing
            XCTAssertEqual(accountOrigin, .existingAccount)
        } catch {
            XCTFail("Login should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertEqual(mockProvider.startAuthCallCount, 1)
        XCTAssertEqual(mockProvider.lastAuthScreenHint, .login)
        XCTAssertEqual(mockProvider.storeCredentialsCallCount, 1)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(auth.idToken, expectedCredentials.idToken)
        XCTAssertEqual(auth.accessToken, expectedCredentials.accessToken)
    }

    func testSignUp_usesSignUpScreenHint() async {
        // Arrange
        mockProvider.mockCredentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: "test-id-token",
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )

        // Act
        do {
            _ = try await auth.signUp()
        } catch {
            XCTFail("Sign up should succeed, but failed with: \(error)")
            return
        }

        // Assert
        XCTAssertEqual(mockProvider.startAuthCallCount, 1)
        XCTAssertEqual(mockProvider.lastAuthScreenHint, .signUp)
    }

    func testLogin_withAuthFailure_doesNotUpdateState() async {
        // Arrange
        mockProvider.shouldFailAuth = true
        let initialLoginState = auth.isLoggedIn

        // Act
        do {
            try await auth.login()
            XCTFail("Expected login to throw but it didn't")
        } catch {
            // Expected to fail
        }

        // Assert
        XCTAssertEqual(mockProvider.startAuthCallCount, 1)
        XCTAssertEqual(mockProvider.storeCredentialsCallCount, 0)
        XCTAssertEqual(auth.isLoggedIn, initialLoginState)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testLogin_withStoreCredentialsFailure_doesNotUpdateState() async {
        // Arrange
        mockProvider.shouldFailStoreCredentials = true
        let initialLoginState = auth.isLoggedIn

        // Act
        do {
            try await auth.login()
            XCTFail("Expected login to throw but it didn't")
        } catch {
            // Expected to fail
        }

        // Assert
        XCTAssertEqual(mockProvider.startAuthCallCount, 1)
        XCTAssertEqual(mockProvider.storeCredentialsCallCount, 1)
        XCTAssertEqual(auth.isLoggedIn, initialLoginState)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    // MARK: - Account Origin Tests

    func testLogin_withNewlyCreatedAccount_returnsNewAccount() async throws {
        // Arrange — created_at within seconds of iat indicates a freshly created account
        let now = Date()
        let idToken = try makeJWT(claims: [
            "iat": now.timeIntervalSince1970,
            "https://ecosia.org/created_at": Self.iso8601Formatter.string(from: now.addingTimeInterval(-2))
        ])
        let credentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: idToken,
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = credentials

        // Act
        do {
            let accountOrigin = try await auth.login()

            // Assert
            XCTAssertEqual(accountOrigin, .newAccount)
        } catch {
            XCTFail("Login should succeed, but failed with: \(error)")
        }
    }

    func testLogin_withExistingAccount_returnsExistingAccount() async throws {
        // Arrange — created_at well before iat indicates an existing account
        let now = Date()
        let idToken = try makeJWT(claims: [
            "iat": now.timeIntervalSince1970,
            "https://ecosia.org/created_at": Self.iso8601Formatter.string(from: now.addingTimeInterval(-86400))
        ])
        let credentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: idToken,
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = credentials

        // Act
        do {
            let accountOrigin = try await auth.login()

            // Assert
            XCTAssertEqual(accountOrigin, .existingAccount)
        } catch {
            XCTFail("Login should succeed, but failed with: \(error)")
        }
    }

    func testLogin_withMissingCreatedAtClaim_defaultsToExistingAccount() async throws {
        // Arrange — JWT without the https://ecosia.org/created_at claim
        let idToken = try makeJWT(claims: [
            "sub": "auth0|12345",
            "iat": Date().timeIntervalSince1970
        ])
        let credentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: idToken,
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = credentials

        // Act
        do {
            let accountOrigin = try await auth.login()

            // Assert
            XCTAssertEqual(accountOrigin, .existingAccount)
        } catch {
            XCTFail("Login should succeed, but failed with: \(error)")
        }
    }

    // MARK: - Chat Threads Opt-Out Tests

    func testLogin_withChatThreadsOptOutTrue_setsHasOptedOutOfChatThreads() async throws {
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: true)

        _ = try await auth.login()

        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertTrue(auth.hasOptedOutOfChatThreads)
    }

    func testLogin_withChatThreadsOptOutFalse_keepsUploadAvailable() async throws {
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: false)

        _ = try await auth.login()

        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertFalse(auth.hasOptedOutOfChatThreads)
    }

    func testLogin_withMissingChatThreadsOptOutClaim_defaultsToFalse() async throws {
        let idToken = try makeJWT(claims: [
            "sub": "auth0|12345",
            "iat": Date().timeIntervalSince1970
        ])
        mockProvider.mockCredentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: idToken,
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )

        _ = try await auth.login()

        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertFalse(auth.hasOptedOutOfChatThreads)
    }

    func testLogout_clearsChatThreadsOptOut() async throws {
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: true)
        _ = try await auth.login()
        XCTAssertTrue(auth.hasOptedOutOfChatThreads)

        try await auth.logout(triggerWebLogout: false)

        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertFalse(auth.hasOptedOutOfChatThreads)
    }

    func testRenewCredentials_reevaluatesChatThreadsOptOutFromNewIdToken() async throws {
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: false)
        _ = try await auth.login()
        XCTAssertFalse(auth.hasOptedOutOfChatThreads)

        mockProvider.canRenewCredentialsResult = true
        mockProvider.hasStoredCredentials = true
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: true)

        try await auth.renewCredentials()

        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertTrue(auth.hasOptedOutOfChatThreads)
    }

    func testSetupTokens_postsChatThreadsOptOutDidChangeWhenClaimFlips() async throws {
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: true)
        let expectation = expectation(forNotification: .EcosiaChatThreadsOptOutDidChange,
                                      object: nil) { notification in
            notification.userInfo?["hasOptedOutOfChatThreads"] as? Bool == true
        }

        _ = try await auth.login()

        await fulfillment(of: [expectation], timeout: 1.0)
        XCTAssertTrue(auth.hasOptedOutOfChatThreads)
    }

    func testRenewCredentials_withUnchangedClaim_doesNotPostChatThreadsOptOutDidChange() async throws {
        mockProvider.mockCredentials = try credentials(chatThreadsOptOut: true)
        let loginPost = expectation(forNotification: .EcosiaChatThreadsOptOutDidChange, object: nil)
        _ = try await auth.login()
        await fulfillment(of: [loginPost], timeout: 1.0)

        let expectation = expectation(forNotification: .EcosiaChatThreadsOptOutDidChange, object: nil)
        expectation.isInverted = true

        mockProvider.canRenewCredentialsResult = true
        mockProvider.hasStoredCredentials = true
        try await auth.renewCredentials()

        await fulfillment(of: [expectation], timeout: 0.5)
        XCTAssertTrue(auth.hasOptedOutOfChatThreads)
    }

    // MARK: - Auth Session Provider Tests

    func testAuthSessionProvider_userID_isKeptAcrossCredentialRenewal() async throws {
        let sessionProvider = EcosiaAuthSessionProvider(authenticationService: auth)
        mockProvider.mockCredentials = try credentials(accessToken: "first-access-token", sub: "auth0|12345")
        _ = try await auth.login()
        XCTAssertEqual(sessionProvider.userID, "auth0|12345")

        mockProvider.canRenewCredentialsResult = true
        mockProvider.hasStoredCredentials = true
        mockProvider.mockCredentials = try credentials(accessToken: "renewed-access-token", sub: "auth0|12345")
        try await auth.renewCredentials()

        XCTAssertEqual(sessionProvider.accessToken, "renewed-access-token")
        XCTAssertEqual(sessionProvider.userID, "auth0|12345")
    }

    func testAuthSessionProvider_userID_isNilAfterLogout() async throws {
        let sessionProvider = EcosiaAuthSessionProvider(authenticationService: auth)
        mockProvider.mockCredentials = try credentials(accessToken: "first-access-token", sub: "auth0|12345")
        _ = try await auth.login()

        try await auth.logout(triggerWebLogout: false)

        XCTAssertNil(sessionProvider.userID)
    }

    // MARK: - Logout Tests

    func testLogout_withTriggerWebLogout_clearsSessionAndCredentials() async {
        // Arrange
        await setupLoggedInState()

        // Act
        do {
            try await auth.logout()
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertEqual(mockProvider.clearSessionCallCount, 1)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testLogout_withoutTriggerWebLogout_clearsCredentialsOnly() async {
        // Arrange
        await setupLoggedInState()

        // Act
        do {
            try await auth.logout(triggerWebLogout: false)
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertEqual(mockProvider.clearSessionCallCount, 0)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testStartLogout_marksLogoutInProgressBeforeItRuns() async throws {
        await setupLoggedInState()

        auth.startLogout(triggerWebLogout: false)

        XCTAssertTrue(auth.isLoggingOut)
        for _ in 0..<50 where auth.isLoggedIn || auth.isLoggingOut {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertFalse(auth.isLoggingOut)
        XCTAssertEqual(mockProvider.clearSessionCallCount, 0)
    }

    func testLogout_withClearSessionFailure_stillClearsCredentials() async {
        // Arrange
        await setupLoggedInState()
        mockProvider.shouldFailClearSession = true

        // Act
        do {
            try await auth.logout()
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertEqual(mockProvider.clearSessionCallCount, 1)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testLogout_withClearCredentialsFailure_maintainsLoggedInState() async {
        // Arrange
        await setupLoggedInState()
        mockProvider.clearCredentialsResult = false

        // Act
        do {
            try await auth.logout()
            XCTFail("Expected logout to throw but it didn't")
        } catch {
            // Expected to fail
        }

        // Assert
        XCTAssertEqual(mockProvider.clearSessionCallCount, 1)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertNotNil(auth.idToken)
        XCTAssertNotNil(auth.accessToken)
    }

    func testLogout_withStaleEASCCookieInSharedStorage_removesIt() async {
        // Arrange: simulate a previous file upload having copied the EASC session
        // cookie into the native cookie jar (see FileUploadAuthCookieSync)
        await setupLoggedInState()
        let storage = HTTPCookieStorage.shared
        let originalEASC = (storage.cookies ?? []).filter { $0.name == Cookie.authSession.rawValue }
        originalEASC.forEach(storage.deleteCookie)
        defer { originalEASC.forEach(storage.setCookie) }

        let staleEASC = makeCookie(name: Cookie.authSession.rawValue, value: "previous-user-session", domain: ".ecosia.org")
        storage.setCookie(staleEASC)
        defer { storage.deleteCookie(staleEASC) }

        // Act
        do {
            try await auth.logout()
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert: the stale cookie must not survive logout, or it could get attached
        // to native requests made under whichever user logs in next
        let remainingNames = (storage.cookies ?? []).map(\.name)
        XCTAssertFalse(remainingNames.contains(Cookie.authSession.rawValue))
    }

    func testLogout_withClearCredentialsFailure_doesNotRemoveEASCCookie() async {
        // Arrange: logout is only considered successful once credentials are cleared,
        // so the EASC cookie in shared storage should be left alone if that fails
        await setupLoggedInState()
        mockProvider.clearCredentialsResult = false
        let storage = HTTPCookieStorage.shared
        let easc = makeCookie(name: Cookie.authSession.rawValue, value: "still-active-session", domain: ".ecosia.org")
        storage.setCookie(easc)
        defer { storage.deleteCookie(easc) }

        // Act
        do {
            try await auth.logout()
            XCTFail("Expected logout to throw but it didn't")
        } catch {
            // Expected to fail
        }

        // Assert
        let remainingNames = (storage.cookies ?? []).map(\.name)
        XCTAssertTrue(remainingNames.contains(Cookie.authSession.rawValue))
    }

    func testLogout_clearsLoggedInImpactCache() async {
        // An explicit logout always means a logged-in account's cached snapshot is now stale -
        // cleared here, in the service, rather than relying on a UI observer to react to the
        // notification (which requires at least one registered browser window to even arrive).
        await setupLoggedInState()
        LoggedInImpactCache.save(ImpactSnapshot(seedCount: 42, currentLevelNumber: 3, currentProgress: 0.5))
        defer { LoggedInImpactCache.clear() }

        // Act
        do {
            try await auth.logout()
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertNil(LoggedInImpactCache.load())
    }

    // MARK: - Retrieve Stored Credentials Tests

    func testRetrieveStoredCredentials_withValidCredentials_updatesState() async {
        // Arrange
        let expectedCredentials = Credentials(
            accessToken: "stored-access-token",
            tokenType: "Bearer",
            idToken: "stored-id-token",
            refreshToken: "stored-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = expectedCredentials
        mockProvider.hasStoredCredentials = true  // Simulate stored credentials

        await waitForInitCredentialRetrieval()

        // Act
        await auth.retrieveStoredCredentials()

        // Assert
        // retrieveCredentials is called twice: once during Auth init and once explicitly
        XCTAssertEqual(mockProvider.retrieveCredentialsCallCount, 2)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(auth.idToken, expectedCredentials.idToken)
        XCTAssertEqual(auth.accessToken, expectedCredentials.accessToken)
    }

    func testRetrieveStoredCredentials_withValidCredentials_doesNotForceRenewal() async {
        // Arrange
        mockProvider.hasStoredCredentials = true

        await waitForInitCredentialRetrieval()
        mockProvider.renewCredentialsCallCount = 0

        // Act
        await auth.retrieveStoredCredentials()

        // Assert
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(mockProvider.renewCredentialsCallCount, 0)
    }

    func testRetrieveStoredCredentials_withFailure_maintainsLoggedOutState() async {
        // Arrange
        mockProvider.shouldFailRetrieveCredentials = true

        await waitForInitCredentialRetrieval()

        // Act
        await auth.retrieveStoredCredentials()

        // Assert
        // retrieveCredentials is called twice: once during Auth init and once explicitly
        XCTAssertEqual(mockProvider.retrieveCredentialsCallCount, 2)
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testRetrieveStoredCredentials_withFailureAfterPreviousLogin_clearsLoggedInImpactCacheAndWasLoggedIn() async {
        // Arrange: flush the init-time automatic retrieval first, then simulate the previous
        // session having ended logged in (persisted across launches) before the explicit retry -
        // this represents credentials that turned out to be invalid (e.g. an expired token)
        // rather than an explicit logout.
        mockProvider.shouldFailRetrieveCredentials = true
        await waitForInitCredentialRetrieval()

        // Cache first, then the flag: whenever a late init-time retrieval reads the flag, it finds the
        // cache already saved, so the end state is the same.
        LoggedInImpactCache.save(ImpactSnapshot(seedCount: 42, currentLevelNumber: 3, currentProgress: 0.5))
        EcosiaAuthenticationService.wasLoggedIn = true
        defer {
            LoggedInImpactCache.clear()
            EcosiaAuthenticationService.wasLoggedIn = false
        }

        // Act
        await auth.retrieveStoredCredentials()

        // Assert
        XCTAssertNil(LoggedInImpactCache.load())
        XCTAssertFalse(EcosiaAuthenticationService.wasLoggedIn)
    }

    func testRetrieveStoredCredentials_withFailureWhileWasLoggedInIsFalse_doesNotClearLoggedInImpactCache() async {
        // An ordinary continuing guest resolves to logged-out on every cold launch too - this
        // must not disturb a cache it never populated in the first place.
        mockProvider.shouldFailRetrieveCredentials = true
        await waitForInitCredentialRetrieval()

        EcosiaAuthenticationService.wasLoggedIn = false
        let snapshot = ImpactSnapshot(seedCount: 7, currentLevelNumber: 2, currentProgress: 0.3)
        LoggedInImpactCache.save(snapshot)
        defer { LoggedInImpactCache.clear() }

        // Act
        await auth.retrieveStoredCredentials()

        // Assert
        XCTAssertEqual(LoggedInImpactCache.load(), snapshot)
    }

    // MARK: - Renew Credentials Tests

    func testRenewCredentials_withRenewableCredentials_renewsAndUpdatesState() async {
        // Arrange
        await setupLoggedInState()
        mockProvider.canRenewCredentialsResult = true
        let renewedCredentials = Credentials(
            accessToken: "renewed-access-token",
            tokenType: "Bearer",
            idToken: "renewed-id-token",
            refreshToken: "renewed-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = renewedCredentials

        // Act
        do {
            try await auth.renewCredentials()
        } catch {
            XCTFail("Renew credentials should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertEqual(mockProvider.canRenewCredentialsCallCount, 1)
        XCTAssertEqual(mockProvider.renewCredentialsCallCount, 1)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(auth.idToken, renewedCredentials.idToken)
        XCTAssertEqual(auth.accessToken, renewedCredentials.accessToken)
    }

    func testRenewCredentials_withNonRenewableCredentials_doesNotRenew() async {
        // Arrange
        await setupLoggedInState()
        mockProvider.canRenewCredentialsResult = false
        let originalIdToken = auth.idToken

        // Act
        do {
            try await auth.renewCredentials()
        } catch {
            XCTFail("Renew credentials should succeed, but failed with: \(error)")
        }

        // Assert
        XCTAssertEqual(mockProvider.canRenewCredentialsCallCount, 1)
        XCTAssertEqual(mockProvider.renewCredentialsCallCount, 0)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(auth.idToken, originalIdToken)
    }

    func testRenewCredentials_withRenewFailure_maintainsCurrentState() async {
        // Arrange
        await setupLoggedInState()
        mockProvider.canRenewCredentialsResult = true
        mockProvider.shouldFailRenewCredentials = true
        let originalIdToken = auth.idToken
        let originalAccessToken = auth.accessToken

        // Act
        do {
            try await auth.renewCredentials()
        } catch {
            // This test expects renewal to fail, so we should catch the error
            // but the test should continue to verify the state is maintained
        }

        // Assert
        XCTAssertEqual(mockProvider.canRenewCredentialsCallCount, 1)
        XCTAssertEqual(mockProvider.renewCredentialsCallCount, 1)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(auth.idToken, originalIdToken)
        XCTAssertEqual(auth.accessToken, originalAccessToken)
    }

    func testRenewCredentials_whenRefreshTokenIsRejected_logsOut() async {
        await setupLoggedInState()
        mockProvider.shouldFailRenewCredentials = true
        mockProvider.mockError = AuthenticationError(
            info: ["error": "invalid_grant", "error_description": "Unknown or invalid refresh token."],
            statusCode: 403
        )

        do {
            try await auth.renewCredentials()
            XCTFail("Expected renewal to fail")
        } catch {}

        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.accessToken)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertEqual(mockProvider.clearSessionCallCount, 0)
    }

    func testRetrieveStoredCredentials_whenRefreshTokenIsRejected_clearsStoredCredentials() async {
        await waitForInitCredentialRetrieval()
        mockProvider.clearCredentialsCallCount = 0
        mockProvider.shouldFailRetrieveCredentials = true
        mockProvider.mockError = CredentialsManagerError.renewFailed

        await auth.retrieveStoredCredentials()
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 0, "Only an invalid_grant cause clears")

        let storage = HTTPCookieStorage.shared
        let easc = makeCookie(name: Cookie.authSession.rawValue, value: "rejected-session", domain: ".ecosia.org")
        storage.setCookie(easc)
        defer { storage.deleteCookie(easc) }
        mockProvider.mockError = AuthenticationError(
            info: ["error": "invalid_grant", "error_description": "Unknown or invalid refresh token."],
            statusCode: 403
        )
        await auth.retrieveStoredCredentials()

        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertEqual(mockProvider.clearSessionCallCount, 0)
        XCTAssertFalse((storage.cookies ?? []).contains { $0.name == Cookie.authSession.rawValue })
    }

    func testRetrieveStoredCredentials_whenRejectedAndClearFails_stillResolvesLoggedOut() async {
        await waitForInitCredentialRetrieval()
        mockProvider.clearCredentialsCallCount = 0
        mockProvider.clearCredentialsResult = false
        mockProvider.shouldFailRetrieveCredentials = true
        mockProvider.mockError = AuthenticationError(
            info: ["error": "invalid_grant", "error_description": "Unknown or invalid refresh token."],
            statusCode: 403
        )

        await auth.retrieveStoredCredentials()

        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 1)
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertTrue(auth.hasResolvedAuthState)
    }

    func testRetrieveStoredCredentials_whenNetworkFails_keepsStoredCredentials() async {
        await waitForInitCredentialRetrieval()
        mockProvider.clearCredentialsCallCount = 0
        mockProvider.shouldFailRetrieveCredentials = true
        mockProvider.mockError = URLError(.notConnectedToInternet)
        let storage = HTTPCookieStorage.shared
        let easc = makeCookie(name: Cookie.authSession.rawValue, value: "active-session", domain: ".ecosia.org")
        storage.setCookie(easc)
        defer { storage.deleteCookie(easc) }

        await auth.retrieveStoredCredentials()

        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 0)
        XCTAssertTrue((storage.cookies ?? []).contains { $0.name == Cookie.authSession.rawValue })
    }

    func testRenewCredentials_whenNetworkFails_staysLoggedIn() async {
        await setupLoggedInState()
        mockProvider.shouldFailRenewCredentials = true
        mockProvider.mockError = URLError(.notConnectedToInternet)

        do {
            try await auth.renewCredentials()
            XCTFail("Expected renewal to fail")
        } catch {}

        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertEqual(mockProvider.clearCredentialsCallCount, 0)
    }

    // MARK: - SSO Methods Tests

    func testGetSessionTransferToken_withLoggedInUser_retrievesSSOCredentials() async {
        // Arrange
        await setupLoggedInState()

        // Note: Due to the type check in Auth.retrieveSSOCredentials(), the mock provider
        // won't be recognized as a NativeToWebSSOAuth0Provider, so getSSOCredentials won't be called
        // In a real implementation, we would need integration tests or a different mocking strategy

        // Act
        await auth.getSessionTransferToken()

        // Assert
        XCTAssertTrue(auth.isLoggedIn)
        // The ssoCredentials will be nil because the type check in Auth.swift fails with the mock
        // This demonstrates that the method completes without error even when SSO is not available
        XCTAssertNil(auth.ssoCredentials)
    }

    func testGetSessionTransferToken_withLoggedOutUser_doesNotRetrieveCredentials() async {
        // Arrange
        XCTAssertFalse(auth.isLoggedIn)

        // Act
        await auth.getSessionTransferToken()

        // Assert
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.ssoCredentials)
    }

    func testGetSessionTokenCookie_withLoggedOutUser_returnsNil() {
        // Arrange
        XCTAssertFalse(auth.isLoggedIn)

        // Act
        let cookie = auth.getSessionTokenCookie()

        // Assert
        XCTAssertNil(cookie)
    }

    func testGetSessionTokenCookie_withLoggedInUserButNoSSOCredentials_returnsNil() async {
        // Arrange
        await setupLoggedInState()

        // Act
        let cookie = auth.getSessionTokenCookie()

        // Assert
        XCTAssertNil(cookie)
    }

    // MARK: - Integration Tests

    func testCompleteAuthFlow_loginLogoutCycle_worksCorrectly() async {
        // Arrange
        XCTAssertFalse(auth.isLoggedIn)

        // Act - Login
        do {
            try await auth.login()
        } catch {
            XCTFail("Login should succeed, but failed with: \(error)")
        }

        // Assert - Logged in
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertNotNil(auth.idToken)
        XCTAssertNotNil(auth.accessToken)

        // Act - Logout
        do {
            try await auth.logout()
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert - Logged out
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    func testCompleteAuthFlow_loginRenewLogoutCycle_worksCorrectly() async {
        // Arrange
        mockProvider.canRenewCredentialsResult = true

        // Act - Login
        do {
            try await auth.login()
        } catch {
            XCTFail("Login should succeed, but failed with: \(error)")
        }
        let originalIdToken = auth.idToken

        // Assert - Logged in
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertNotNil(originalIdToken)

        // Act - Renew
        let renewedCredentials = Credentials(
            accessToken: "renewed-access-token",
            tokenType: "Bearer",
            idToken: "renewed-id-token",
            refreshToken: "renewed-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = renewedCredentials
        do {
            try await auth.renewCredentials()
        } catch {
            XCTFail("Renew credentials should succeed, but failed with: \(error)")
        }

        // Assert - Credentials renewed
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertNotEqual(auth.idToken, originalIdToken)
        XCTAssertEqual(auth.idToken, renewedCredentials.idToken)

        // Act - Logout
        do {
            try await auth.logout()
        } catch {
            XCTFail("Logout should succeed, but failed with: \(error)")
        }

        // Assert - Logged out
        XCTAssertFalse(auth.isLoggedIn)
        XCTAssertNil(auth.idToken)
        XCTAssertNil(auth.accessToken)
    }

    // MARK: - Helper Methods

    /// ISO 8601 formatter with fractional seconds, matching the format Auth0 uses for `created_at`.
    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private func setupLoggedInState() async {
        let credentials = Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: "test-id-token",
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
        mockProvider.mockCredentials = credentials
        mockProvider.hasStoredCredentials = true  // Simulate having stored credentials

        do {
            try await auth.login()
        } catch {
            XCTFail("Login should not fail in test setup: \(error)")
        }

        mockProvider.startAuthCallCount = 0
        mockProvider.storeCredentialsCallCount = 0
    }

    private func makeCookie(name: String, value: String, domain: String) -> HTTPCookie {
        HTTPCookie(properties: [
            .name: name,
            .value: value,
            .domain: domain,
            .path: "/",
            .expires: Date(timeIntervalSinceNow: 60 * 60),
        ])!
    }

    /// Creates a minimal valid JWT string with the given payload claims.
    ///
    /// The token has the structure `header.payload.signature` where header and payload
    /// are Base64URL-encoded JSON. The signature is a placeholder since we don't verify it.
    private func makeJWT(claims: [String: Any]) throws -> String {
        let header = #"{"alg":"RS256","typ":"JWT"}"#
        let payloadData = try JSONSerialization.data(withJSONObject: claims)
        let payload = try XCTUnwrap(String(data: payloadData, encoding: .utf8))

        func base64URLEncode(_ string: String) -> String {
            Data(string.utf8)
                .base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }

        return "\(base64URLEncode(header)).\(base64URLEncode(payload)).mock-signature"
    }

    private func credentials(accessToken: String, sub: String) throws -> Credentials {
        Credentials(
            accessToken: accessToken,
            tokenType: "Bearer",
            idToken: try makeJWT(claims: ["sub": sub, "iat": Date().timeIntervalSince1970]),
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
    }

    private func credentials(chatThreadsOptOut: Bool) throws -> Credentials {
        let idToken = try makeJWT(claims: [
            "sub": "auth0|12345",
            "iat": Date().timeIntervalSince1970,
            "https://ecosia.org/chat_threads_opt_out": chatThreadsOptOut
        ])
        return Credentials(
            accessToken: "test-access-token",
            tokenType: "Bearer",
            idToken: idToken,
            refreshToken: "test-refresh-token",
            expiresIn: Date().addingTimeInterval(3600),
            scope: "openid profile email"
        )
    }

    private func waitForInitCredentialRetrieval(
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        // Wait for the retrieval to finish, not just to reach the provider: its failure path reads and
        // resets `wasLoggedIn` and the impact cache afterwards, on another thread.
        let deadline = Date().addingTimeInterval(1)
        while (mockProvider.retrieveCredentialsCallCount < 1 || !auth.hasResolvedAuthState) && Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }

        XCTAssertEqual(
            mockProvider.retrieveCredentialsCallCount,
            1,
            "Expected init-time credential retrieval before explicit test call",
            file: file,
            line: line
        )
    }
}
// swiftlint:enable implicitly_unwrapped_optional
