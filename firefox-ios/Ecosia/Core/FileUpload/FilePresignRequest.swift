// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// POST to the AI Worker to obtain a presigned upload URL and `file_id`.
///
/// The route is protected by `setAuthNoOptOut` + `requireScopes(['write:conversations'])`.
/// Today the middleware reads the web session cookies (`EASC` or `ESID`); Bearer token support for
/// native Auth0 clients is a pending backend change (see spike branch notes).
struct FilePresignRequest: BaseRequest {

    var method: HTTPMethod { .post }

    var path: String { "/v2/conversations/files/upload" }

    var queryParameters: [String: String]?

    var body: Data?

    var additionalHeaders: [String: String]?

    init(
        accessToken: String,
        webSessionCookies: [HTTPCookie] = [],
        cookieStorage: HTTPCookieStorage = .shared,
        apiRoot: URL = Environment.current.urlProvider.apiRoot
    ) {
        var headers = [
            "Authorization": "Bearer \(accessToken)",
            "X-API-Version": "v1",
        ]
        if let cookieHeader = Self.cookieHeaderValue(
            cookieStorage: cookieStorage,
            apiRoot: apiRoot,
            webSessionCookies: webSessionCookies
        ) {
            headers["Cookie"] = cookieHeader
        }
        additionalHeaders = headers
    }

    /// Merges cookies already stored for the API host with the explicit web session cookies.
    static func cookieHeaderValue(
        cookieStorage: HTTPCookieStorage,
        apiRoot: URL,
        webSessionCookies: [HTTPCookie]
    ) -> String? {
        var cookiesByName: [String: String] = [:]
        for cookie in cookieStorage.cookies(for: apiRoot) ?? [] {
            cookiesByName[cookie.name] = cookie.value
        }
        for cookie in webSessionCookies {
            cookiesByName[cookie.name] = cookie.value
        }
        guard !cookiesByName.isEmpty else { return nil }
        return cookiesByName
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "; ")
    }
}
