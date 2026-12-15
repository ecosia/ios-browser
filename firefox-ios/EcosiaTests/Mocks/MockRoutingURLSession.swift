// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
@testable import Ecosia

/// Serves registered responses by URL and 404 for anything else.
final class MockRoutingURLSession: Ecosia.URLSessionProtocol, @unchecked Sendable {
    // Every mutable property below is only touched inside `locked`, which makes `@unchecked Sendable` safe.
    private let lock = NSLock()
    private var responses: [URL: (data: Data, status: Int)] = [:]
    private var requests: [URL] = []
    private var requestHandler: (@Sendable (URL) async -> Void)?

    /// Runs while each request is in flight, so a test can act before the response is returned.
    var onRequest: (@Sendable (URL) async -> Void)? {
        get { locked { requestHandler } }
        set { locked { requestHandler = newValue } }
    }

    var requestedURLs: [URL] {
        locked { requests }
    }

    func respond(to url: URL, with data: Data, status: Int = 200) {
        locked { responses[url] = (data, status) }
    }

    func requestCount(for url: URL) -> Int {
        requestedURLs.filter { $0 == url }.count
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        let onRequest = locked {
            requests.append(url)
            return requestHandler
        }
        await onRequest?(url)
        let response = locked { responses[url] }
        let status = response?.status ?? 404
        let httpResponse = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (response?.data ?? Data(), httpResponse)
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}
