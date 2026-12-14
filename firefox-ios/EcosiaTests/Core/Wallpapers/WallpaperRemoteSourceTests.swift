// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

@MainActor
final class WallpaperRemoteSourceTests: XCTestCase {

    private let session = MockWallpaperSession()
    private let suiteName = "WallpaperRemoteSourceTests-\(UUID().uuidString)"
    private lazy var userDefaults = UserDefaults(suiteName: suiteName)!
    private lazy var manifestFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
        .appendingPathComponent(WallpaperManifest.FileName)
    private var now = WallpaperFixtures.date()
    private var mockManifestData = Data()
    private var mockManifest = WallpaperManifest(items: [])

    private let kenyaPortrait = "ecosia-projects/africa/kenya/mobile/kenya_tablet_portrait.v1.webp"
    private let kenyaLandscape = "ecosia-projects/africa/kenya/mobile/kenya_tablet_landscape.v1.webp"

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockManifestData = try WallpaperFixtures.mockManifestData
        mockManifest = try WallpaperFixtures.mockManifest
    }

    override func tearDown() {
        userDefaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: manifestFileURL.deletingLastPathComponent())
        super.tearDown()
    }

    private func makeSource() -> WallpaperRemoteSource {
        WallpaperRemoteSource(manifestURL: WallpaperFixtures.manifestURL,
                              session: session,
                              userDefaults: userDefaults,
                              manifestFileURL: manifestFileURL,
                              now: { [unowned self] in self.now })
    }

    private func serveManifest(_ data: Data? = nil, status: Int = 200) {
        session.respond(to: WallpaperFixtures.manifestURL, with: data ?? mockManifestData, status: status)
    }

    private func updatedSource() async -> WallpaperRemoteSource {
        serveManifest()
        let source = makeSource()
        _ = await source.updateManifestIfOutdated()
        return source
    }

    private var manifestRequestCount: Int {
        session.requestCount(for: WallpaperManifest.FileName)
    }

    // MARK: - Manifest

    func test_updateManifest_decodesAndSavesTheManifest() async {
        serveManifest()
        let source = makeSource()

        let didUpdate = await source.updateManifestIfOutdated()

        XCTAssertTrue(didUpdate)
        XCTAssertEqual(source.manifest, mockManifest)
        XCTAssertEqual(try? Data(contentsOf: manifestFileURL), mockManifestData)
    }

    func test_init_loadsTheSavedManifestWithoutNetwork() async {
        _ = await updatedSource()

        let relaunched = makeSource()

        XCTAssertEqual(relaunched.manifest, mockManifest)
        XCTAssertEqual(manifestRequestCount, 1)
    }

    func test_updateManifest_fetchesAtMostOnceEvery24Hours() async {
        let source = await updatedSource()

        now = now.addingTimeInterval(23 * 60 * 60)
        let updatedEarly = await source.updateManifestIfOutdated()
        XCTAssertFalse(updatedEarly)
        XCTAssertEqual(manifestRequestCount, 1)

        now = now.addingTimeInterval(60 * 60)
        let updatedAfterADay = await source.updateManifestIfOutdated()
        XCTAssertTrue(updatedAfterADay)
        XCTAssertEqual(manifestRequestCount, 2)
    }

    func test_updateManifest_failedFetchKeepsTheLastGoodManifest() async {
        let source = await updatedSource()
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        serveManifest(Data(), status: 404)

        let didUpdate = await source.updateManifestIfOutdated()

        XCTAssertFalse(didUpdate)
        XCTAssertEqual(source.manifest, mockManifest)
        XCTAssertEqual(manifestRequestCount, 2)
    }

    func test_updateManifest_afterFailuresWaitsTwiceAsLongBeforeEachRetry() async {
        serveManifest(Data(), status: 503)
        let source = makeSource()
        _ = await source.updateManifestIfOutdated()

        let retryDelay = WallpaperRemoteSource.FirstRetryDelay
        for delay in [retryDelay, retryDelay * 2, retryDelay * 4] {
            let requestsBefore = manifestRequestCount
            now = now.addingTimeInterval(delay - 1)
            _ = await source.updateManifestIfOutdated()
            XCTAssertEqual(manifestRequestCount, requestsBefore, "Retried before \(delay)s")

            now = now.addingTimeInterval(1)
            _ = await source.updateManifestIfOutdated()
            XCTAssertEqual(manifestRequestCount, requestsBefore + 1, "Didn't retry after \(delay)s")
        }
    }

    func test_updateManifest_retryDelayStopsGrowingAtADay() async {
        serveManifest(Data(), status: 503)
        let source = makeSource()
        for _ in 0..<20 {
            _ = await source.updateManifestIfOutdated()
            now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        }

        let requestsBefore = manifestRequestCount
        _ = await source.updateManifestIfOutdated()

        XCTAssertEqual(manifestRequestCount, requestsBefore + 1)
    }

    func test_updateManifest_successAfterAFailureResetsTheRetryDelay() async {
        serveManifest(Data(), status: 503)
        let source = makeSource()
        _ = await source.updateManifestIfOutdated()
        now = now.addingTimeInterval(WallpaperRemoteSource.FirstRetryDelay)
        serveManifest()
        let didUpdate = await source.updateManifestIfOutdated()
        XCTAssertTrue(didUpdate)

        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        serveManifest(Data(), status: 503)
        _ = await source.updateManifestIfOutdated()
        now = now.addingTimeInterval(WallpaperRemoteSource.FirstRetryDelay)
        _ = await source.updateManifestIfOutdated()

        XCTAssertEqual(manifestRequestCount, 4)
    }

    func test_updateManifest_invalidJSONKeepsTheLastGoodManifest() async {
        let source = await updatedSource()
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        serveManifest(Data("{ not json".utf8))

        let didUpdate = await source.updateManifestIfOutdated()

        XCTAssertFalse(didUpdate)
        XCTAssertEqual(source.manifest, mockManifest)
        XCTAssertEqual(try? Data(contentsOf: manifestFileURL), mockManifestData)
    }

    func test_init_withTheSavedFileMissingFetchesTheManifestAgain() async throws {
        _ = await updatedSource()
        try FileManager.default.removeItem(at: manifestFileURL)

        let relaunched = makeSource()
        XCTAssertNil(relaunched.manifest)
        let didUpdate = await relaunched.updateManifestIfOutdated()

        XCTAssertTrue(didUpdate)
        XCTAssertEqual(relaunched.manifest, mockManifest)
        XCTAssertEqual(manifestRequestCount, 2)
    }

    func test_init_withAnUndecodableSavedFileFetchesTheManifestAgain() async throws {
        _ = await updatedSource()
        try Data("{ not json".utf8).write(to: manifestFileURL)

        let relaunched = makeSource()
        XCTAssertNil(relaunched.manifest)
        let didUpdate = await relaunched.updateManifestIfOutdated()

        XCTAssertTrue(didUpdate)
        XCTAssertEqual(relaunched.manifest, mockManifest)
        XCTAssertEqual(try? Data(contentsOf: manifestFileURL), mockManifestData)
    }

    func test_updateManifest_whileAFetchIsRunningReturnsFalseWithoutFetchingAgain() async {
        serveManifest()
        session.holdResponses(to: WallpaperManifest.FileName)
        let source = makeSource()

        async let firstUpdate = source.updateManifestIfOutdated()
        await session.waitForRequest(to: WallpaperManifest.FileName)
        let secondUpdate = await source.updateManifestIfOutdated()
        session.releaseHeldResponses()
        let firstResult = await firstUpdate

        XCTAssertTrue(firstResult)
        XCTAssertFalse(secondUpdate)
        XCTAssertEqual(manifestRequestCount, 1)
    }

    func test_updateManifest_whenSavingFailsStillUsesTheFetchedManifest() async throws {
        // A file where the manifest's folder should be makes saving fail.
        try Data().write(to: manifestFileURL.deletingLastPathComponent())
        serveManifest()
        let source = makeSource()

        let didUpdate = await source.updateManifestIfOutdated()

        XCTAssertTrue(didUpdate)
        XCTAssertEqual(source.manifest, mockManifest)
        XCTAssertNil(try? Data(contentsOf: manifestFileURL))
    }

    func test_defaultSession_skipsTheHTTPCache() {
        XCTAssertNil(WallpaperRemoteSource.defaultSession.configuration.urlCache)
    }

    func test_imageURL_resolvesPathsAgainstTheManifestURL() {
        XCTAssertEqual(makeSource().imageURL(for: "abstract-nature/forest/mobile/forest_thumbnail.v1.webp")?.absoluteString,
                       "https://cdn.example.org/wallpapers/v1/abstract-nature/forest/mobile/forest_thumbnail.v1.webp")
    }

    func test_imageURL_rejectsEmptyAndBlankPaths() {
        let source = makeSource()

        for path in ["", " ", "   ", "\n", " \t\n "] {
            XCTAssertNil(source.imageURL(for: path), "Resolved \(String(reflecting: path))")
        }
    }

    func test_imageURL_resolvesUnusualPathsLikeABrowserWould() {
        let source = makeSource()
        let expectedURLs = [
            "https://cdn.example.org/other/forest.webp": "https://cdn.example.org/other/forest.webp",
            "/other/forest.webp": "https://cdn.example.org/other/forest.webp",
            "../forest.webp": "https://cdn.example.org/wallpapers/forest.webp",
            "forest.webp?v=2": "https://cdn.example.org/wallpapers/v1/forest.webp?v=2",
            "forest image.webp": "https://cdn.example.org/wallpapers/v1/forest%20image.webp",
            " forest.webp": "https://cdn.example.org/wallpapers/v1/%20forest.webp"
        ]

        for (path, expectedURL) in expectedURLs {
            XCTAssertEqual(source.imageURL(for: path)?.absoluteString, expectedURL, "Resolving \(String(reflecting: path))")
        }
    }

    // MARK: - Images

    func test_fetchImages_withoutALandscapeFileFetchesOnlyThePortrait() async throws {
        session.respondWithImage(to: kenyaPortrait)

        let images = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait))

        XCTAssertEqual(images.portrait, WallpaperFixtures.imageData)
        XCTAssertNil(images.landscape)
        XCTAssertEqual(session.requestedURLs, [WallpaperFixtures.url(kenyaPortrait)])
    }

    func test_fetchImages_fetchesBothOrientations() async throws {
        session.respondWithImage(to: kenyaPortrait)
        session.respond(to: WallpaperFixtures.url(kenyaLandscape), with: WallpaperFixtures.landscapeImageData)

        let images = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: kenyaLandscape))

        XCTAssertEqual(images.portrait, WallpaperFixtures.imageData)
        XCTAssertEqual(images.landscape, WallpaperFixtures.landscapeImageData)
        XCTAssertEqual(Set(session.requestedURLs), Set([WallpaperFixtures.url(kenyaPortrait), WallpaperFixtures.url(kenyaLandscape)]))
    }

    func test_fetchImages_failsWhenTheLandscapeDownloadFails() async {
        session.respondWithImage(to: kenyaPortrait)

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: kenyaLandscape))
            XCTFail("Expected the missing landscape image to fail the download")
        } catch WallpaperRemoteSource.DownloadError.badResponse(let url, let status) {
            XCTAssertEqual(url, WallpaperFixtures.url(kenyaLandscape))
            XCTAssertEqual(status, 404)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_fetchImages_failsWhenThePortraitDownloadFails() async {
        session.respondWithImage(to: kenyaLandscape)

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: kenyaLandscape))
            XCTFail("Expected the missing portrait image to fail the download")
        } catch WallpaperRemoteSource.DownloadError.badResponse(let url, let status) {
            XCTAssertEqual(url, WallpaperFixtures.url(kenyaPortrait))
            XCTAssertEqual(status, 404)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_fetchImages_rejectsAnEmptyOrBlankPortraitWithoutRequestingAnything() async {
        for path in ["", " "] {
            do {
                _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: path))
                XCTFail("Expected \(String(reflecting: path)) to fail")
            } catch WallpaperRemoteSource.DownloadError.invalidPath(let invalidPath) {
                XCTAssertEqual(invalidPath, path)
            } catch {
                XCTFail("Unexpected error: \(error)")
            }
        }
        XCTAssertTrue(session.requestedURLs.isEmpty)
    }

    func test_imageURL_rejectsPathsOnAnotherHost() {
        let source = makeSource()

        for path in ["https://other.example.org/forest.webp", "//other.example.org/forest.webp", "http://other.example.org/forest.webp"] {
            XCTAssertNil(source.imageURL(for: path), "Resolved \(path)")
        }
    }

    func test_fetchImages_rejectsAnImageOnAnotherHostWithoutRequestingIt() async {
        let otherHostPath = "https://other.example.org/forest.webp"

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: otherHostPath))
            XCTFail("Expected an image on another host to fail")
        } catch WallpaperRemoteSource.DownloadError.invalidPath(let invalidPath) {
            XCTAssertEqual(invalidPath, otherHostPath)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        XCTAssertTrue(session.requestedURLs.isEmpty)
    }

    func test_fetchImages_rejectsAnEmptyLandscapePath() async {
        session.respondWithImage(to: kenyaPortrait)

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: ""))
            XCTFail("Expected an empty landscape path to fail")
        } catch WallpaperRemoteSource.DownloadError.invalidPath(let invalidPath) {
            XCTAssertEqual(invalidPath, "")
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_fetchImages_rejectsADownloadThatIsNotAnImage() async {
        session.respond(to: WallpaperFixtures.url(kenyaPortrait), with: Data("<html>".utf8))

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait))
            XCTFail("Expected a non-image download to fail")
        } catch WallpaperRemoteSource.DownloadError.notAnImage {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
