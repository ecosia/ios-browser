// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client
@testable import Ecosia

/// Serves registered responses by URL and 404 for anything else; held URLs wait for `releaseHeldResponses()`.
final class MockWallpaperSession: Ecosia.URLSessionProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [URL: (data: Data, status: Int)] = [:]
    private var requests: [URL] = []
    private var heldURLs: Set<URL> = []
    private var heldRequests: [CheckedContinuation<Void, Never>] = []

    var requestedURLs: [URL] {
        locked { requests }
    }

    func respond(to url: URL, with data: Data, status: Int = 200) {
        locked { responses[url] = (data, status) }
    }

    func respondWithImage(to path: String) {
        respond(to: WallpaperFixtures.url(path), with: WallpaperFixtures.imageData)
    }

    func holdResponses(to path: String) {
        locked { _ = heldURLs.insert(WallpaperFixtures.url(path)) }
    }

    func releaseHeldResponses() {
        let held = locked {
            let held = heldRequests
            heldURLs = []
            heldRequests = []
            return held
        }
        held.forEach { $0.resume() }
    }

    func requestCount(for path: String) -> Int {
        requestedURLs.filter { $0 == WallpaperFixtures.url(path) }.count
    }

    /// Waits up to a second for `path` to be requested, so a test can act while that download is in flight.
    func waitForRequest(to path: String) async {
        for _ in 0..<1_000 where requestCount(for: path) == 0 {
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        await withCheckedContinuation { continuation in
            let isHeld = locked {
                requests.append(url)
                guard heldURLs.contains(url) else { return false }
                heldRequests.append(continuation)
                return true
            }
            if !isHeld { continuation.resume() }
        }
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

final class MockEcosiaWallpaperStore: EcosiaWallpaperStore {
    var currentWallpaper: Wallpaper = .baseWallpaper
    var hasStoredWallpaper = false
    var images: [String: Data] = [:]
    private(set) var setCurrentWallpaperCallCount = 0

    func setCurrentWallpaper(_ wallpaper: Wallpaper) throws {
        currentWallpaper = wallpaper
        hasStoredWallpaper = true
        setCurrentWallpaperCallCount += 1
    }

    func writeImage(_ data: Data, named name: String) throws {
        images[name] = data
    }

    func hasImage(named name: String) -> Bool {
        images[name] != nil
    }

    func removeImagesOfOtherWallpapers() {
        let currentID = currentWallpaper.id
        images = images.filter { $0.key.hasPrefix(currentID + "_") }
    }
}
