// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import WebKit

// MARK: - Cookie Types

public enum Cookie: String, CaseIterable {
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4128796/Cookies#ECFG
    case main = "ECFG"
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4128796/Cookies#ECCC
    case consent = "ECCC"
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4128796/Cookies#ECUNL
    case unleash = "ECUNL"
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4128796/Cookies#ECAIO
    case aiOverviews = "ECAIO"
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4128796/Cookies#ECNOAI
    case aiFreeSearching = "ECNOAI"
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4128796/Cookies#EASC
    case authSession = "EASC"
    // https://ecosia.atlassian.net/wiki/spaces/DEV/pages/4382425090/2026-02-12+-+Server-Side+Session+Management+with+ElastiCache
    case sessionId = "__Http-ESID"

    // MARK: - URLProvider Management

    /// Mutable static for testing purposes - marked nonisolated(unsafe) as it's only modified in test setup
    /// Based on [Swift Concurrency Agent Skill](https://github.com/AvdLee/Swift-Concurrency-Agent-Skill)
    nonisolated(unsafe) private static var _urlProvider: URLProvider?

    /// Cookie types present in the last `received` call, to detect removals. Only mutated from the cookie observer on the main thread.
    nonisolated(unsafe) private(set) static var receivedCookieTypes: Set<Cookie> = []

    static func resetReceivedCookieTypes() {
        receivedCookieTypes = []
    }

    /// Sets the URLProvider for all cookie operations. Primarily used for testing.
    /// If not set, defaults to EcosiaEnvironment.current.urlProvider
    public static func setURLProvider(_ provider: URLProvider) {
        _urlProvider = provider
    }

    /// Resets the URLProvider to use the default EcosiaEnvironment.current.urlProvider
    public static func resetURLProvider() {
        _urlProvider = nil
    }

    /// Gets the current URLProvider, defaulting to EcosiaEnvironment.current.urlProvider if not explicitly set
    static var urlProvider: URLProvider {
        return _urlProvider ?? EcosiaEnvironment.current.urlProvider
    }

    // MARK: - Init
    /// Initialized enum using HTTPCookie object's name. Also checks domain matches Ecosia.
    /// - Parameters:
    ///   - cookie: HTTPCookie
    init?(_ cookie: HTTPCookie) {
        let ecosiaDomain = Cookie.urlProvider.domain
        guard cookie.domain == ".\(ecosiaDomain)" else {
            return nil
        }
        self.init(cookie.name)
    }

    init?(_ name: String) {
        self.init(rawValue: name)
    }

    var name: String {
        rawValue
    }

    // MARK: - Cookie Handler Factory

    private var handler: CookieHandler {
        switch self {
        case .main:
            return MainCookieHandler()
        case .consent:
            return ConsentCookieHandler()
        case .unleash:
            return UnleashCookieHandler()
        case .aiOverviews:
            return AIOverviewsCookieHandler()
        case .aiFreeSearching:
            return AIFreeSearchingCookieHandler()
        case .authSession, .sessionId:
            return AuthSessionCookieHandler(cookie: self)
        }
    }

    /// Creates a Main Cookie for the specified mode.
    /// - Parameters:
    ///   - mode: The cookie mode (standard or incognito)
    /// - Returns: An HTTPCookie configured for the specified mode.
    private static func makeMain(withMode mode: CookieMode) -> HTTPCookie? {
        return MainCookieHandler(mode: mode).makeCookie()
    }

    // MARK: - Public Interface

    /// The current environment's live web session cookie; `EASC` cookies from other environments can share the jar.
    public static func authSessionCookie(in cookies: [HTTPCookie], now: Date = Date()) -> HTTPCookie? {
        cookies.first { Cookie($0) == .authSession && !$0.isExpired(at: now) }
    }

    /// Processes received cookies.
    /// - Parameters:
    ///   - cookies: The full list of cookies in the store, so that cookies missing since the previous call are reported as removed.
    ///   - cookieStore: WKHTTPCookieStore where cookies are set. Used when cookies need to be overwritten.
    /// - Returns: The cookie types removed since the previous call
    @discardableResult
    public static func received(_ cookies: [HTTPCookie], in cookieStore: CookieStoreProtocol) -> Set<Cookie> {
        let currentDate = Date()
        var currentCookieTypes = Set<Cookie>()
        cookies.forEach { cookie in
            guard let cookieType = Cookie(cookie), !cookie.isExpired(at: currentDate) else { return }
            currentCookieTypes.insert(cookieType)
            cookieType.handler.received(cookie, in: cookieStore)
        }

        let removedCookieTypes = receivedCookieTypes.subtracting(currentCookieTypes)
        receivedCookieTypes = currentCookieTypes
        removedCookieTypes.forEach { $0.handler.removed(in: cookieStore) }
        // Posted once when both go together, so that it triggers a single check
        if !removedCookieTypes.isDisjoint(with: [.authSession, .sessionId]) {
            NotificationCenter.default.post(name: .EcosiaAuthSessionCookieRemoved, object: nil)
        }
        return removedCookieTypes
    }

    /// Creates cookies for all required types for web view configuration.
    /// - Parameters:
    ///   - isPrivate: Whether to create cookies for private browsing mode
    /// - Returns: An array of HTTPCookie for all required types
    public static func makeRequiredCookies(isPrivate: Bool) -> [HTTPCookie] {
        var cookies: [HTTPCookie] = []

        Cookie.allCases.forEach { cookieType in
            switch cookieType {
            case .main:
                let mainMode: CookieMode = isPrivate ? .incognito : .standard
                if let cookie = makeMain(withMode: mainMode) {
                    cookies.append(cookie)
                }
            default:
                if let cookie = cookieType.handler.makeCookie() {
                    cookies.append(cookie)
                }
            }
        }

        return cookies
    }

    /// Creates cookies related to search settings for `searchSettingsChanged` notification.
    /// - Parameter isPrivate: Whether to create cookies for private browsing mode
    /// - Returns: An array of HTTPCookie for all search setting specific types
    public static func makeSearchSettingsObserverCookies(isPrivate: Bool) -> [HTTPCookie] {
        var cookies: [HTTPCookie] = []

        Cookie.allCases.forEach { cookieType in
            switch cookieType {
            case .main:
                let mainMode: CookieMode = isPrivate ? .incognito : .standard
                if let cookie = makeMain(withMode: mainMode) {
                    cookies.append(cookie)
                }
            case .aiOverviews, .aiFreeSearching:
                if let cookie = cookieType.handler.makeCookie() {
                    cookies.append(cookie)
                }
            default:
                break
            }
        }

        return cookies
    }
}

extension HTTPCookie {
    /// WebKit can still list a cookie for a moment after its expiry
    func isExpired(at date: Date) -> Bool {
        expiresDate.map { $0 <= date } ?? false
    }
}
