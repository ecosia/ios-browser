// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

@MainActor
final class ImageCacheLoaderPrefetchTests: XCTestCase {

    private let session = MockRoutingURLSession()
    private let cache = URLCache(memoryCapacity: 10_000_000, diskCapacity: 0)
    private let kenya = WallpaperFixtures.url("kenya_thumbnail.v1.webp")
    private let spain = WallpaperFixtures.url("spain_thumbnail.v1.webp")

    private func prefetch(_ urls: [URL]) async {
        await ImageCacheLoader.prefetch(urls, session: session, cache: cache)
    }

    private func isCached(_ url: URL) -> Bool {
        cache.cachedResponse(for: URLRequest(url: url)) != nil
    }

    func test_prefetch_cachesEveryImage() async {
        session.respond(to: kenya, with: WallpaperFixtures.imageData)
        session.respond(to: spain, with: WallpaperFixtures.imageData)

        await prefetch([kenya, spain])

        XCTAssertTrue(isCached(kenya))
        XCTAssertTrue(isCached(spain))
    }

    func test_prefetch_skipsImagesThatAreCachedAlready() async {
        session.respond(to: kenya, with: WallpaperFixtures.imageData)
        await prefetch([kenya])

        await prefetch([kenya])

        XCTAssertEqual(session.requestCount(for: kenya), 1)
    }

    func test_prefetch_downloadsANewVersionOfACachedImage() async {
        let kenyaV2 = WallpaperFixtures.url("kenya_thumbnail.v2.webp")
        session.respond(to: kenya, with: WallpaperFixtures.imageData)
        session.respond(to: kenyaV2, with: WallpaperFixtures.imageData)
        await prefetch([kenya])

        await prefetch([kenyaV2])

        XCTAssertEqual(session.requestCount(for: kenyaV2), 1)
        XCTAssertTrue(isCached(kenyaV2))
    }

    func test_prefetch_keepsGoingAfterAFailedImage() async {
        session.respond(to: spain, with: WallpaperFixtures.imageData)

        await prefetch([kenya, spain])

        XCTAssertFalse(isCached(kenya))
        XCTAssertTrue(isCached(spain))
    }

    func test_prefetch_retriesAFailedImageNextTime() async {
        await prefetch([kenya])
        session.respond(to: kenya, with: WallpaperFixtures.imageData)

        await prefetch([kenya])

        XCTAssertTrue(isCached(kenya))
    }

    func test_prefetch_doesNotCacheAnErrorPage() async {
        session.respond(to: kenya, with: WallpaperFixtures.imageData, status: 500)

        await prefetch([kenya])

        XCTAssertFalse(isCached(kenya))
    }

    func test_prefetch_doesNotCacheAFileThatIsNotAnImage() async {
        session.respond(to: kenya, with: Data("not an image".utf8))

        await prefetch([kenya])

        XCTAssertFalse(isCached(kenya))
    }
}
