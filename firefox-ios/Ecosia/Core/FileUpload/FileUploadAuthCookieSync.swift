// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import WebKit

/// Bridges the web session cookies from the WKWebView cookie jar into `HTTPCookieStorage.shared`.
///
/// Native API calls (`URLSession`) do not see cookies that only exist in
/// `WKWebsiteDataStore`. The AI Worker presign route currently authenticates via
/// the `EASC` or `ESID` session cookie (web login), not the Auth0 Bearer token.
enum FileUploadAuthCookieSync {

    /// Copies the web session cookies from WK into shared storage and returns them for explicit request headers.
    @discardableResult
    @MainActor
    static func syncWebSessionCookiesToSharedStorage(
        urlProvider: URLProvider = Environment.current.urlProvider,
        cookieStore: CookieStoreProtocol? = nil
    ) async -> WebSessionCookies {
        let store = cookieStore ?? WKWebsiteDataStore.default().httpCookieStore
        let webCookies = WebSessionCookies(in: await store.allCookies())

        guard webCookies.isPresent else {
            let sharedCookies = WebSessionCookies(in: HTTPCookieStorage.shared.cookies(for: urlProvider.apiRoot) ?? [])
            EcosiaLogger.network.error(
                "[FileUpload] No web session cookie in WK cookie store (shared storage: \(sharedCookies.state)) — " +
                    "presign may return 401 until web session is established"
            )
            return sharedCookies
        }

        // A copy of a cookie the web no longer has would be sent along with the live one
        AuthSessionCookieHandler.clearFromSharedStorage()
        webCookies.all.forEach(HTTPCookieStorage.shared.setCookie)
        EcosiaLogger.network.info("[FileUpload] Synced web session cookies to HTTPCookieStorage: \(webCookies.state)")
        return webCookies
    }
}

enum FileUploadAuthDiagnostics {

    static func logAccessTokenScopes(_ accessToken: String, grantedScope: String? = nil) {
        let scopes = EcosiaAuthScopes.parseScopeClaim(from: accessToken)
            ?? grantedScope.map(EcosiaAuthScopes.parseScopeString)

        guard let scopes else {
            EcosiaLogger.network.error("[FileUpload] Could not determine token scopes from JWT or granted scope")
            return
        }

        let joined = scopes.sorted().joined(separator: " ")
        let hasWriteConversations = scopes.contains("write:conversations")
        EcosiaLogger.network.info(
            "[FileUpload] Token scopes: \(joined) (write:conversations=\(hasWriteConversations))"
        )
        if !hasWriteConversations {
            EcosiaLogger.network.error(
                "[FileUpload] Token is missing write:conversations — CredentialsManager scope refresh is required"
            )
        }
    }
}
