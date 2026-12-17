// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Auth0
import WebKit
import Common

/**
 The `EcosiaAuthenticationService` class manages user authentication, credential storage, and session management using Auth0.
 
 This class provides a centralized interface for all authentication operations in the Ecosia app,
 including login, logout, credential renewal, and session token management for web-to-native SSO..
 */
public final class EcosiaAuthenticationService: @unchecked Sendable {

    // MARK: - Public Properties

    /// The shared singleton instance of the EcosiaAuthenticationService class.
    nonisolated(unsafe) public static let shared = EcosiaAuthenticationService()

    /// The default credentials manager used across the application.
    /// This is a static property to ensure consistent credential storage.
    nonisolated(unsafe) public static let defaultCredentialsManager: CredentialsManagerProtocol = DefaultCredentialsManager()

    /// The Auth0 provider responsible for authentication operations.
    /// This can be customized to use different authentication flows (e.g., web auth, native-to-web SSO).
    public let auth0Provider: Auth0ProviderProtocol

    // MARK: - Private Properties

    /// The current ID token for the authenticated user.
    /// This token contains user identity information and is used for authentication.
    public private(set) var idToken: String?

    /// The current access token for the authenticated user.
    /// This token is used to access protected resources.
    public private(set) var accessToken: String?

    /// OAuth scopes granted with the current access token (from Auth0 token response).
    private(set) var grantedScope: String?

    /// The current SSO credentials for session transfer between web and native contexts.
    private(set) var ssoCredentials: SSOCredentials?

    /// Indicates whether the user is currently logged in.
    /// This property is automatically updated when login/logout operations complete successfully.
    public private(set) var isLoggedIn: Bool = false

    /// Whether `isLoggedIn` reflects a confirmed state rather than the initial default.
    /// `isLoggedIn` starts `false` before the stored-credentials check on launch completes, so a
    /// reader that can't tell the two apart may mistake "not yet checked" for "confirmed logged out".
    public private(set) var hasResolvedAuthState: Bool = false

    /// `logout()` deletes the web session before clearing credentials, so `isLoggedIn` alone can't tell that loss apart from an unexpected one.
    public private(set) var isLoggingOut: Bool = false

    private static let wasLoggedInKey = "EcosiaAuthenticationService.wasLoggedIn"

    /// Whether the user was logged in as of the last confirmed transition (login, logout, or a
    /// successful credential renewal/retrieval) - persisted across launches, unlike `isLoggedIn`,
    /// which always restarts at `false` until this launch's own credential check resolves. Lets a
    /// reader tell "this session's stored credentials just turned out to be invalid" (e.g. an
    /// expired token) apart from "this device was never logged in to begin with", since both
    /// resolve to the same `isLoggedIn == false` on cold launch.
    public static var wasLoggedIn: Bool {
        get { UserDefaults.standard.bool(forKey: wasLoggedInKey) }
        set { UserDefaults.standard.set(newValue, forKey: wasLoggedInKey) }
    }

    /// Whether the authenticated user has opted out of chat history / chat threads.
    /// `false` when signed out, when the ID token cannot be decoded, or when
    /// the `https://ecosia.org/chat_threads_opt_out` ID-token claim is missing.
    public private(set) var hasOptedOutOfChatThreads: Bool = false

    /// The current user's profile information from Auth0.
    /// This includes name, email, profile picture URL, etc.
    public private(set) var userProfile: UserProfile? {
        didSet {
            NotificationCenter.default.post(name: .EcosiaUserProfileUpdated, object: nil)
        }
    }

    /// For testing: Skip fetching user info from Auth0 to avoid HTTP calls
    var skipUserInfoFetch: Bool = false

    // MARK: - Initialization

    /**
     Initializes a new instance of the `Auth` class with a specified authentication provider.
     
     - Parameter auth0Provider: An object conforming to `Auth0ProviderProtocol` that handles
       the actual authentication operations. Defaults to `WebAuth0Provider()` for standard web authentication.
     
     - Note: The initializer automatically attempts to retrieve any stored credentials from the previous session.
     */
    public init(auth0Provider: Auth0ProviderProtocol = NativeToWebSSOAuth0Provider()) {
        self.auth0Provider = auth0Provider
        Task { [weak self] in
            await self?.retrieveStoredCredentials()
        }
    }

    /// Logs in the user asynchronously and stores credentials if successful.
    /// - Returns: An `AccountOrigin` indicating whether the user created a new account or signed in to an existing one.
    /// - Throws: `AuthError.userCancelled` if user cancels the authentication,
    ///           `AuthError.authenticationFailed` if Auth0 authentication fails,
    ///           `AuthError.credentialStorageError` if credential storage throws an error,
    ///           `AuthError.credentialStorageFailed` if credential storage returns false.
    @discardableResult
    public func login() async throws -> AccountOrigin {
        try await authenticate(screenHint: .login)
    }

    /// Creates a new account asynchronously and stores credentials if successful.
    /// - Returns: An `AccountOrigin` indicating whether the user created a new account or signed in to an existing one.
    /// - Throws: Same errors as `login()`.
    @discardableResult
    public func signUp() async throws -> AccountOrigin {
        try await authenticate(screenHint: .signUp)
    }

    @discardableResult
    private func authenticate(screenHint: AuthScreenHint) async throws -> AccountOrigin {
        // First, attempt authentication
        let credentials: Credentials
        do {
            credentials = try await auth0Provider.startAuth(screenHint: screenHint)
            EcosiaLogger.auth.info("Authentication successful")
        } catch {
            EcosiaLogger.auth.error("Authentication failed: \(error)")

            // Check if user cancelled the login operation
            if let webAuthError = error as? WebAuthError,
               case .userCancelled = webAuthError {
                EcosiaLogger.auth.info("User cancelled login operation")
                throw AuthError.userCancelled
            }

            throw AuthError.authenticationFailed(error)
        }

        return try await persistAuthenticatedCredentials(credentials)
    }

    @discardableResult
    private func persistAuthenticatedCredentials(_ credentials: Credentials) async throws -> AccountOrigin {
        // Determine account origin from ID token claims
        let accountOrigin = credentials.accountOrigin
        EcosiaLogger.auth.info("Account origin: \(accountOrigin == .newAccount ? "new account" : "existing account")")

        // Then, attempt to store credentials
        do {
            let didStore = try auth0Provider.storeCredentials(credentials)
            if didStore {
                setupTokensWithCredentials(credentials,
                                           settingLoggedInStateTo: true,
                                           accountOrigin: accountOrigin,
                                           source: .login)
                if !skipUserInfoFetch {
                    await fetchUserInfoFromAuth0(accessToken: credentials.accessToken)
                }
                EcosiaLogger.auth.info("Login completed successfully")
            } else {
                EcosiaLogger.auth.error("Credential storage failed (returned false)")
                throw AuthError.credentialsStorageFailed
            }
        } catch {
            EcosiaLogger.auth.error("Credential storage error: \(error)")
            throw AuthError.credentialsStorageError(error)
        }

        return accountOrigin
    }

    /// Whether the current session includes conversation API scopes.
    public var hasConversationScopes: Bool {
        EcosiaAuthScopes.hasConversationScopes(in: accessToken ?? "", grantedScope: grantedScope)
    }

    /// Starts a logout without waiting for it, marking it in progress right away so that nothing reacts to the web
    /// session it removes in the meantime (e.g. a web sign-out page loading while the native logout is scheduled).
    public func startLogout(triggerWebLogout: Bool = true) {
        isLoggingOut = true
        Task {
            do {
                try await logout(triggerWebLogout: triggerWebLogout)
            } catch {
                EcosiaLogger.auth.error("Logout failed: \(error)")
            }
        }
    }

    /// Logs out the user with option to skip web logout (for web-initiated logout)
    /// - Parameter triggerWebLogout: Whether to clear the web session. Defaults to true.
    /// - Throws: `AuthError.userCancelled` if user cancels the logout web session,
    ///           `AuthError.sessionClearingFailed` if both web session and credential clearing fail,
    ///           `AuthError.credentialsClearingFailed` if only credential clearing fails.
    public func logout(triggerWebLogout: Bool = true) async throws {
        isLoggingOut = true
        defer { isLoggingOut = false }

        var sessionClearingError: Error?

        // First, try to clear the web session if requested
        if triggerWebLogout {
            do {
                try await auth0Provider.clearSession()
                EcosiaLogger.auth.info("Web session cleared successfully")
            } catch {
                sessionClearingError = error
                EcosiaLogger.auth.error("Failed to clear web session: \(error)")

                // Check if user cancelled the logout operation
                if let webAuthError = error as? WebAuthError,
                   case .userCancelled = webAuthError {
                    EcosiaLogger.auth.info("User cancelled logout operation")
                    throw AuthError.userCancelled
                }
            }
        }

        // Then, try to clear stored credentials
        let credentialsCleared = auth0Provider.clearCredentials()

        if credentialsCleared {
            setupTokensWithCredentials(nil, source: .logout)

            // Stale SSO credentials would otherwise let getSessionTokenCookie() hand out
            // the previous user's session transfer token before the next login refreshes it.
            ssoCredentials = nil
            // A stale web session cookie left in the native cookie jar (copied there for file
            // uploads) would get attached to native requests for whichever user logs in next.
            AuthSessionCookieHandler.clearFromSharedStorage()

            // Clear user profile on logout
            try await ImageCacheLoader.clearCache(for: userProfile?.pictureURL)
            userProfile = nil
            EcosiaLogger.auth.info("Credentials cleared successfully")

            // If we had a session clearing error but credentials cleared successfully,
            // we still consider the logout successful since the user is logged out locally
            if let sessionError = sessionClearingError {
                EcosiaLogger.auth.notice("Logout completed with web session clearing warning: \(sessionError)")
            }
        } else {
            // If credentials clearing failed, throw appropriate error
            if let sessionError = sessionClearingError {
                // Both session and credentials clearing failed
                throw AuthError.sessionClearingFailed(sessionError)
            } else if auth0Provider.canRenewCredentials() {
                // Only credentials clearing failed, as we can still renew them
                throw AuthError.credentialsClearingFailed
            }
        }
    }

    /**
     Retrieves stored credentials asynchronously from secure storage.
     
     This method attempts to retrieve previously stored credentials from the device's secure storage.
     If successful, it updates the authentication state and credential properties.
     
     - Note: This method is automatically called during initialization to restore the user's
       authentication state from a previous session.
     
     ## Error Handling
     
     If credential retrieval fails (e.g., no stored credentials, corrupted data, or keychain access issues),
     the method will log the error and leave the user in an unauthenticated state.
     */
    public func retrieveStoredCredentials() async {
        do {
            let credentials = try await TokenSpendTracker.$trigger.withValue("launch") {
                try await auth0Provider.retrieveCredentials()
            }
            setupTokensWithCredentials(credentials, settingLoggedInStateTo: true, source: .stored)
            if !skipUserInfoFetch {
                await fetchUserInfoFromAuth0(accessToken: credentials.accessToken)
            }
            EcosiaLogger.auth.info("Retrieved stored credentials successfully")

            // No forced renewal here: `retrieveCredentials()` already renews expired credentials, and with
            // refresh token rotation every extra renewal spends a refresh token. Callers that need fresh
            // claims or scopes (e.g. file upload) force a renewal themselves.
            await dispatchAuthStateChange(isLoggedIn: self.isLoggedIn, fromCredentialRetrieval: true)
        } catch {
            if TokenSpendTracker.isRefreshTokenRejection(error) {
                // The SDK keeps a rejected refresh token, which would otherwise be spent again on every launch
                EcosiaLogger.auth.notice("Stored refresh token rejected, clearing credentials: \(error)")
                if !auth0Provider.clearCredentials() {
                    EcosiaLogger.auth.sentry("Failed to clear credentials after a rejected refresh token")
                }
                AuthSessionCookieHandler.clearFromSharedStorage()
            } else {
                EcosiaLogger.auth.error("Failed to retrieve credentials: \(error)")
            }
            // Even if retrieval fails, dispatch state loaded as false
            await dispatchAuthStateChange(isLoggedIn: false, fromCredentialRetrieval: true)
        }
    }

    /**
     Forces a credential renewal with the stored refresh token, regardless of the access token's expiry.

     Use it only when fresh tokens or claims are required (e.g. after a 401, or to re-read ID token claims
     and scopes): with refresh token rotation, every renewal spends the current refresh token.
     Does nothing if there is no refresh token to renew with.

     - Note: This method will update the credential properties with the new tokens upon successful renewal.
       If Auth0 rejects the refresh token, it logs out natively, since the session can't be recovered.
     - Parameter trigger: What requested the renewal, reported if Auth0 rejects the refresh token.
     */
    public func renewCredentials(trigger: String = "forcedRenew") async throws {
        guard auth0Provider.canRenewCredentials() else {
            EcosiaLogger.auth.info("No renewable credentials available")
            return
        }

        do {
            let credentials = try await TokenSpendTracker.$trigger.withValue(trigger) {
                try await auth0Provider.renewCredentials()
            }
            setupTokensWithCredentials(credentials, settingLoggedInStateTo: true, source: .renew)
            EcosiaLogger.auth.info("Renewed credentials successfully")
        } catch {
            // Expected once the refresh token is revoked or gone, or the user is deleted, so not a Sentry error
            if error.isRefreshTokenRejection {
                EcosiaLogger.auth.notice("Refresh token rejected by the renewal, logging out: \(error)")
                await logOutAfterRefreshTokenRejection()
            } else {
                EcosiaLogger.auth.error("Failed to renew credentials: \(error)")
            }
            throw AuthError.credentialsRenewalFailed(error)
        }
    }

    private func logOutAfterRefreshTokenRejection() async {
        guard isLoggedIn, !isLoggingOut else { return }
        do {
            try await logout(triggerWebLogout: false)
        } catch {
            EcosiaLogger.auth.error("Logout after refresh token rejection failed: \(error)")
        }
    }

    private enum CredentialApplySource: String {
        case login
        case logout
        case stored
        case renew
    }

    /// Helper method to setup tokens and login flag
    private func setupTokensWithCredentials(_ credentials: Credentials?,
                                            settingLoggedInStateTo newIsLoggedIn: Bool = false,
                                            accountOrigin: AccountOrigin? = nil,
                                            source: CredentialApplySource) {
        self.idToken = credentials?.idToken
        self.accessToken = credentials?.accessToken
        self.grantedScope = credentials?.scope
        // Decode only when credentials (and therefore an ID token) are present.
        // Signed-out / no-account states keep the default `false` and never read a claim.
        let previousHasOptedOutOfChatThreads = self.hasOptedOutOfChatThreads
        self.hasOptedOutOfChatThreads = credentials?.hasOptedOutOfChatThreads ?? false
        let previousIsLoggedIn = self.isLoggedIn
        self.isLoggedIn = newIsLoggedIn
        Self.wasLoggedIn = newIsLoggedIn

        let claimDetails = credentials?.chatThreadsOptOutClaimLogDetails()
            ?? "no-credentials optedOut=false"
        EcosiaLogger.auth.info(
            "chat-threads-opt-out applied source=\(source.rawValue) environment=\(Environment.current) isLoggedIn=\(newIsLoggedIn) \(claimDetails)"
        )

        // The claim can flip on a token refresh without a login transition, so this is
        // posted independently of the `isLoggedIn` guard below.
        // Observers (NTP upload control) touch UIKit and must run on the main queue;
        // `setupTokensWithCredentials` is called from auth Tasks on cooperative threads.
        if previousHasOptedOutOfChatThreads != hasOptedOutOfChatThreads {
            let optedOutForNotification = hasOptedOutOfChatThreads
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: .EcosiaChatThreadsOptOutDidChange,
                    object: nil,
                    userInfo: ["hasOptedOutOfChatThreads": optedOutForNotification]
                )
            }
        }

        // Only dispatch the auth state change when the login state actually transitions,
        // to avoid triggering observers (e.g. EcosiaAuthUIStateProvider.registerVisitIfNeeded)
        // on every token refresh when the user is already logged in.
        guard previousIsLoggedIn != newIsLoggedIn else { return }
        Task {
            await dispatchAuthStateChange(isLoggedIn: isLoggedIn, fromCredentialRetrieval: false, accountOrigin: accountOrigin)
        }
    }

    /// Fetches detailed user information from Auth0's userInfo endpoint
    private func fetchUserInfoFromAuth0(accessToken: String) async {
        do {
            let userInfo = try await Auth0
                .authentication(clientId: auth0Provider.settings.id,
                                domain: auth0Provider.settings.domain)
                .userInfo(withAccessToken: accessToken)
                .start()

            // Update user profile with actual data from Auth0
            self.userProfile = UserProfile(
                name: userInfo.name ?? userInfo.nickname,
                email: userInfo.email,
                picture: userInfo.picture?.absoluteString,
                sub: userInfo.sub
            )

            EcosiaLogger.auth.info("Updated user profile with Auth0 data: name=\(userInfo.name ?? "nil"), email=\(userInfo.email ?? "nil"), picture=\(userInfo.picture?.absoluteString ?? "nil")")
        } catch {
            EcosiaLogger.auth.error("Failed to fetch user info from Auth0: \(error)")
        }
    }
}

extension EcosiaAuthenticationService {

    // MARK: - SSO Methods

    /**
     Retrieves the session transfer token for native-to-web SSO.
     
     This method obtains a session transfer token that can be used to authenticate the user
     in web contexts without requiring them to log in again. This enables seamless transitions
     between native and web experiences.
     
     - Note: This method requires the user to be logged in and only works with providers that
       support SSO credentials (e.g., `NativeToWebSSOAuth0Provider`).
     
     ## Prerequisites
     
     - User must be logged in (`isLoggedIn` must be `true`)
     - The auth provider must support SSO credential retrieval

     - Parameter trigger: What requested the transfer, reported if Auth0 rejects the refresh token.
     */
    @discardableResult
    public func getSessionTransferToken(trigger: String = "sso") async -> SessionTransferTokenResult {
        guard isLoggedIn else {
            EcosiaLogger.auth.notice("Cannot get session transfer token - user not logged in")
            return .unavailable
        }
        guard let authProvider = auth0Provider as? NativeToWebSSOAuth0Provider else {
            ssoCredentials = nil
            return .unavailable
        }
        do {
            ssoCredentials = try await TokenSpendTracker.$trigger.withValue(trigger) {
                try await authProvider.getSSOCredentials()
            }
            EcosiaLogger.session.info("Retrieved session transfer token for SSO")
            return .retrieved
        } catch {
            ssoCredentials = nil
            // Expected once the refresh token is revoked or gone, or the user is deleted, so not a Sentry error
            if error.isRefreshTokenRejection {
                EcosiaLogger.auth.notice("Refresh token rejected by the SSO exchange: \(error)")
                return .refreshTokenRejected
            }
            EcosiaLogger.auth.sentry("Failed to retrieve SSO credentials: \(error)")
            return .unavailable
        }
    }

    /**
     Returns a session token cookie for web authentication.
     
     This method creates an HTTP cookie containing the session transfer token that can be used
     to authenticate the user in web views or web contexts.
     
     - Returns: An `HTTPCookie` object containing the session transfer token, or `nil` if the user
       is not logged in or no session token is available.
     
     ## Usage
     
     ```swift
     if let cookie = auth.getSessionTokenCookie() {
         webView.configuration.websiteDataStore.httpCookieStore.setCookie(cookie)
     }
     ```
     */
    public func getSessionTokenCookie() -> HTTPCookie? {
        guard isLoggedIn else {
            EcosiaLogger.auth.notice("Cannot create session cookie - user not logged in")
            return nil
        }
        return makeSessionTokenCookieWithSSOCredentials(ssoCredentials)
    }

    /**
     Creates an HTTP cookie containing the session transfer token.
     
     This method constructs a properly formatted HTTP cookie that can be used to authenticate
     the user in web contexts. The cookie includes security attributes and expiration information.
     
     - Parameter ssoCredentials: The SSO credentials containing the session transfer token.
     - Returns: An `HTTPCookie` object configured for the Auth0 domain, or `nil` if credentials are unavailable.
     
     ## Cookie Properties
     
     The created cookie includes:
     - Domain: Set to the Auth0 domain from the provider settings
     - Path: Set to "/" for site-wide access
     - Name: "auth0_session_transfer_token"
     - Value: The session transfer token
     - Expires: Set to the token's expiration time
     - Secure: Set to `true` for HTTPS-only transmission
     */
    private func makeSessionTokenCookieWithSSOCredentials(_ ssoCredentials: SSOCredentials?) -> HTTPCookie? {
        guard let ssoCredentials else {
            EcosiaLogger.auth.notice("No SSO credentials available to create session cookie")
            return nil
        }
        return HTTPCookie(properties: [
            .domain: auth0Provider.settings.cookieDomain,
            .path: "/",
            .name: "auth0_session_transfer_token",
            .value: ssoCredentials.sessionTransferToken,
            .expires: ssoCredentials.expiresIn,
            .secure: true
        ])
    }
}

extension EcosiaAuthenticationService {

    // MARK: - State Management Integration

    /**
     Dispatches authentication state changes to the new state management system
     and posts legacy notifications for backward compatibility.
     
     - Parameters:
     -   isLoggedIn: Current authentication status
     -   fromCredentialRetrieval: Whether this is from credential retrieval (for state loaded)
     */
    private func dispatchAuthStateChange(isLoggedIn: Bool, fromCredentialRetrieval: Bool, accountOrigin: AccountOrigin? = nil) async {
        // Determine the correct action type
        let actionType: EcosiaAuthActionType
        if fromCredentialRetrieval {
            actionType = .authStateLoaded
        } else if isLoggedIn {
            actionType = .userLoggedIn
        } else {
            actionType = .userLoggedOut
        }

        if !isLoggedIn {
            clearLoggedInImpactCacheIfNeeded(actionType: actionType)
        }
        hasResolvedAuthState = true

        // Dispatch to the new state management system
        EcosiaBrowserWindowAuthManager.shared.dispatchAuthState(isLoggedIn: isLoggedIn, actionType: actionType, accountOrigin: accountOrigin)
    }

    /// Clears the shared logged-in impact cache directly, here, rather than relying on a UI
    /// observer to react to the notification dispatched above: `EcosiaBrowserWindowAuthManager`
    /// only notifies registered browser windows, and can have none registered yet when this
    /// resolves (e.g. very early in launch) - in which case no observer would ever hear about it
    /// and the cache would stay stale on disk for the next launch to read.
    private func clearLoggedInImpactCacheIfNeeded(actionType: EcosiaAuthActionType) {
        switch actionType {
        case .userLoggedOut:
            // An explicit logout always means a logged-in account's snapshot is now stale.
            LoggedInImpactCache.clear()
        case .authStateLoaded where Self.wasLoggedIn:
            // Credential resolution confirmed logged-out, but the previous session was logged
            // in (e.g. an expired token) rather than an explicit logout. An ordinary continuing
            // guest, whose wasLoggedIn is already false, is unaffected.
            LoggedInImpactCache.clear()
            Self.wasLoggedIn = false
        default:
            break
        }
    }
}

fileprivate extension Error {
    var isRefreshTokenRejection: Bool {
        if let managerError = self as? CredentialsManagerError,
           managerError == .noCredentials || managerError == .noRefreshToken {
            return true
        }
        let cause = (self as? CredentialsManagerError)?.cause ?? self
        return (cause as? AuthenticationError)?.code == "invalid_grant"
    }
}
