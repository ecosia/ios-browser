// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

/// Serves registered responses by URL and 404 for anything else.
final class MockWallpaperSession: Ecosia.URLSessionProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [URL: (data: Data, status: Int)] = [:]
    private var requests: [URL] = []

    var requestedURLs: [URL] {
        locked { requests }
    }

    func respond(to url: URL, with data: Data, status: Int = 200) {
        locked { responses[url] = (data, status) }
    }

    func respondWithImage(to path: String) {
        respond(to: WallpaperFixtures.url(path), with: WallpaperFixtures.imageData)
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        let response = locked {
            requests.append(url)
            return responses[url]
        }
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
