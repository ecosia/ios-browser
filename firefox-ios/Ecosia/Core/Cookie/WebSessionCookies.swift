// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import WebKit

/// The current environment's live web session cookies. Either one means the user is signed in on web.
public struct WebSessionCookies: Sendable {

    public static let sentryTag = "web_session_cookies"

    /// `EASC`
    public let authSession: HTTPCookie?
    /// `__Http-ESID`
    public let sessionId: HTTPCookie?

    public init(in cookies: [HTTPCookie], now: Date = Date()) {
        // Cookies from other environments can share the jar
        func liveCookie(_ type: Cookie) -> HTTPCookie? {
            cookies.first { Cookie($0) == type && !$0.isExpired(at: now) }
        }
        authSession = liveCookie(.authSession)
        sessionId = liveCookie(.sessionId)
    }

    /// Reads the web view's shared, non-private cookie store.
    @MainActor
    public static func current() async -> WebSessionCookies {
        let cookieStore: CookieStoreProtocol = WKWebsiteDataStore.default().httpCookieStore
        return WebSessionCookies(in: await cookieStore.allCookies())
    }

    public var all: [HTTPCookie] {
        [authSession, sessionId].compactMap { $0 }
    }

    public var isPresent: Bool {
        !all.isEmpty
    }

    /// Value of the `sentryTag` tag
    public var state: String {
        switch (authSession, sessionId) {
        case (.some, .some): return "both"
        case (.some, .none): return "easc"
        case (.none, .some): return "esid"
        case (.none, .none): return "none"
        }
    }

    /// `EASC` is cleared before a transfer but `ESID` isn't, so only a new `ESID` value shows that the transfer signed in.
    public func isSignedIn(since previousSessionId: String?) -> Bool {
        authSession != nil || (sessionId != nil && sessionId?.value != previousSessionId)
    }
}
