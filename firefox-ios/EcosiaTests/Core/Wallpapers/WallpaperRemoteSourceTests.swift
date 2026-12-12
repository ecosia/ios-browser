// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import XCTest
@testable import Ecosia

@MainActor
final class WallpaperRemoteSourceTests: XCTestCase {

    private let session = MockWallpaperSession()
    private let suiteName = "WallpaperRemoteSourceTests-\(UUID().uuidString)"
    private lazy var userDefaults = UserDefaults(suiteName: suiteName)!
    private lazy var manifestFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
        .appendingPathComponent("ios.v1.json")
    private var now = WallpaperFixtures.date()
    private var mockManifestData = Data()
    private var mockManifest = WallpaperManifest(items: [])

    private let manifestPath = "ios.v1.json"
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
        session.requestedURLs.filter { $0 == WallpaperFixtures.manifestURL }.count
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

    func test_updateManifest_failedFetchKeepsTheLastGoodManifestAndRetries() async {
        let source = await updatedSource()
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        serveManifest(Data(), status: 404)

        let firstTry = await source.updateManifestIfOutdated()
        let secondTry = await source.updateManifestIfOutdated()

        XCTAssertFalse(firstTry)
        XCTAssertFalse(secondTry)
        XCTAssertEqual(source.manifest, mockManifest)
        XCTAssertEqual(manifestRequestCount, 3)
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
        session.holdResponses(to: manifestPath)
        let source = makeSource()

        async let firstUpdate = source.updateManifestIfOutdated()
        await session.waitForRequest(to: manifestPath)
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

    func test_url_resolvesPathsAgainstTheManifestURL() {
        XCTAssertEqual(makeSource().url(for: "abstract-nature/forest/mobile/forest_thumbnail.v1.webp")?.absoluteString,
                       "https://cdn.example.org/wallpapers/v1/abstract-nature/forest/mobile/forest_thumbnail.v1.webp")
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
        let landscapeData = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 1)).pngData { _ in }
        session.respondWithImage(to: kenyaPortrait)
        session.respond(to: WallpaperFixtures.url(kenyaLandscape), with: landscapeData)

        let images = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: kenyaLandscape))

        XCTAssertEqual(images.portrait, WallpaperFixtures.imageData)
        XCTAssertEqual(images.landscape, landscapeData)
        XCTAssertEqual(Set(session.requestedURLs), [WallpaperFixtures.url(kenyaPortrait), WallpaperFixtures.url(kenyaLandscape)])
    }

    func test_fetchImages_failsWhenTheLandscapeDownloadFails() async {
        session.respondWithImage(to: kenyaPortrait)

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: kenyaLandscape))
            XCTFail("Expected the missing landscape image to fail the download")
        } catch WallpaperRemoteSource.DownloadError.badResponse(let url) {
            XCTAssertEqual(url, WallpaperFixtures.url(kenyaLandscape))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_fetchImages_failsWhenThePortraitDownloadFails() async {
        session.respondWithImage(to: kenyaLandscape)

        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: kenyaPortrait, landscape: kenyaLandscape))
            XCTFail("Expected the missing portrait image to fail the download")
        } catch WallpaperRemoteSource.DownloadError.badResponse(let url) {
            XCTAssertEqual(url, WallpaperFixtures.url(kenyaPortrait))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_fetchImages_rejectsAPathThatIsNotAURL() async {
        do {
            _ = try await makeSource().fetchImages(WallpaperImageFiles(portrait: ""))
            XCTFail("Expected an empty path to fail")
        } catch WallpaperRemoteSource.DownloadError.invalidPath {
            XCTAssertTrue(session.requestedURLs.isEmpty)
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
