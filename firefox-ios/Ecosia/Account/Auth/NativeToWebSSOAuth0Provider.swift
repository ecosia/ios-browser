// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Auth0
import WebKit

// Ecosia: @unchecked Sendable because the struct stores protocol existentials
// (Auth0SettingsProviderProtocol, CredentialsManagerProtocol) that are not Sendable.
/// Native to Web SSO implementation of `Auth0ProviderProtocol` using Auth0's SDK and performing Native to Web SSO via REST API to perform the session token exchange.
public struct NativeToWebSSOAuth0Provider: Auth0ProviderProtocol, @unchecked Sendable {

    public let settings: Auth0SettingsProviderProtocol
    public let credentialsManager: CredentialsManagerProtocol
    private let environment: Environment

    public init(settings: Auth0SettingsProviderProtocol = DefaultAuth0SettingsProvider(),
                credentialsManager: CredentialsManagerProtocol? = nil,
                environment: Environment = .current) {
        self.settings = settings
        self.credentialsManager = credentialsManager ?? EcosiaAuthenticationService.defaultCredentialsManager
        self.environment = environment
    }

    public var webAuth: WebAuth {
        configuredWebAuth(screenHint: .login)
    }

    public func startAuth(screenHint: AuthScreenHint) async throws -> Credentials {
        return try await configuredWebAuth(screenHint: screenHint).start()
    }

    private func configuredWebAuth(screenHint: AuthScreenHint) -> WebAuth {
        makeHttpsWebAuth()
            .useEphemeralSession()
            .audience(environment.urlProvider.authApiAudience.absoluteString)
            .scope(EcosiaAuthScopes.oauthScope)
            .parameters(["screen_hint": screenHint.rawValue])
    }

    /// Custom clearSession implementation that bypasses Auth0's default logout alert
    /// We provide immediate logout without any confirmation popups for better UX
    public func clearSession() async throws {
        // Skip calling webAuth.clearSession() to avoid Auth0's native logout alert
        // Logout happens immediately without any confirmation dialogs by clearing the web session cookies
        await clearWebSessionCookies()
        EcosiaLogger.auth.info("Web session cookies cleared successfully")
    }

    /// Clears all `EASC` and `ESID` cookies and any cookie scoped to the Auth0 tenant
    /// domain (e.g. `login.ecosia.org`) from the WKWebView's cookie store.
    ///
    /// The native login uses `.useEphemeralSession()` so it never leaves an Auth0 SSO session cookie behind, but the
    /// invisible tab used for session transfer runs on shared, persistent store so we must explictly clear the SSO cookie that is
    /// set by Auth0's custom domain - otherwise we risk silently re-using the previous user's still-valid Auth0 session.
    /// We don't know that cookie's name because it varies by tenant/SDK, so it's matched by domain instead.
    private func clearWebSessionCookies() async {
        let cookieStore = await WKWebsiteDataStore.default().httpCookieStore
        let auth0Domain = settings.domain
        let cookiesToClear = await cookieStore.allCookies().filter {
            $0.name == Cookie.authSession.name ||
            $0.name == Cookie.sessionId.name ||
            $0.domain == auth0Domain ||
            $0.domain == ".\(auth0Domain)" ||
            $0.domain.hasSuffix(".\(auth0Domain)")
        }
        for cookie in cookiesToClear {
            await cookieStore.deleteCookie(cookie)
        }
    }
}

extension NativeToWebSSOAuth0Provider {

    /// Requests the `session_token` by exchanging the stored `refresh_token`.
    ///
    /// Goes through the credentials manager so that, with refresh token rotation enabled, the new
    /// refresh token returned by the exchange is persisted in place of the spent one.
    ///
    /// - Returns: A `session_token` as `SessionToken` (a `String` type).
    /// - Throws: An error if the retrieval fails.
    public func getSSOCredentials() async throws -> SSOCredentials {
        try await credentialsManager.ssoCredentials()
    }
}
