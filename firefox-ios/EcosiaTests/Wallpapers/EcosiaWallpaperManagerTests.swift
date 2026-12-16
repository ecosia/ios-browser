// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client
@testable import Ecosia

@MainActor
final class EcosiaWallpaperManagerTests: XCTestCase {

    private let session = MockRoutingURLSession()
    private let store = MockEcosiaWallpaperStore()
    private let suiteName = "EcosiaWallpaperManagerTests-\(UUID().uuidString)"
    private lazy var userDefaults = UserDefaults(suiteName: suiteName)!
    private lazy var manifestFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
        .appendingPathComponent("ios.v1.json")
    private var now = WallpaperFixtures.date()

    private let kenyaPhone = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v2.webp")
    private let kenyaPhonePortraitV3 = "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v3.webp"
    private let kenyaPhoneLandscape = "ecosia-projects/africa/kenya/mobile/kenya_phone_landscape.v1.webp"
    private let kenyaTablet = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_tablet_portrait.v1.webp",
                                                  landscape: "ecosia-projects/africa/kenya/mobile/kenya_tablet_landscape.v1.webp")
    private let kenya = Wallpaper(id: "kenya", textColor: nil, cardColor: nil, logoTextColor: nil)
    private let emptyManifestData = Data(#"{"items": []}"#.utf8)
    private var mockManifestData = Data()
    private var refreshStartedDuringADownload: Task<Void, Never>?
    private let kenyaThumbnail = "ecosia-projects/africa/kenya/mobile/kenya_thumbnail.v1.webp"
    private let topLevelThumbnail = "top-level-image/mobile/top-level-image_thumbnail.v1.webp"

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockManifestData = try WallpaperFixtures.mockManifestData
    }

    override func tearDown() {
        userDefaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: manifestFileURL.deletingLastPathComponent())
        super.tearDown()
    }

    private func makeManager(device: WallpaperDevice = .phone) -> EcosiaWallpaperManager {
        let remoteSource = WallpaperRemoteSource(manifestURL: WallpaperFixtures.manifestURL,
                                                 session: session,
                                                 userDefaults: userDefaults,
                                                 manifestFileURL: manifestFileURL,
                                                 now: { [unowned self] in self.now })
        return EcosiaWallpaperManager(remoteSource: remoteSource,
                                      store: store,
                                      device: device,
                                      now: { [unowned self] in self.now })
    }

    private func serveManifest(_ data: Data? = nil, status: Int = 200) {
        session.respond(to: WallpaperFixtures.manifestURL, with: data ?? mockManifestData, status: status)
    }

    /// Ages the saved manifest past its maximum age, so the next check fetches `data`.
    private func expireManifest(serving data: Data? = nil) {
        serveManifest(data)
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
    }

    private func kenyaPortraitV3ManifestData() throws -> Data {
        try WallpaperFixtures.mockManifestData(replacing: "kenya_phone_portrait.v2", with: "kenya_phone_portrait.v3")
    }

    private func serveImage(_ path: String) {
        session.respond(to: WallpaperFixtures.url(path), with: WallpaperFixtures.imageData)
    }

    private func serveImages(_ files: WallpaperImageFiles) {
        serveImage(files.portrait)
        if let landscape = files.landscape {
            serveImage(landscape)
        }
    }

    private func requestCount(for path: String) -> Int {
        session.requestCount(for: WallpaperFixtures.url(path))
    }

    private func loadedManager(device: WallpaperDevice = .phone) async -> EcosiaWallpaperManager {
        serveManifest()
        let manager = makeManager(device: device)
        await manager.checkForUpdates()
        return manager
    }

    private func managerShowingKenya(device: WallpaperDevice = .phone) async throws -> EcosiaWallpaperManager {
        let manager = await loadedManager(device: device)
        serveImages(device == .tablet ? kenyaTablet : kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        return manager
    }

    private func thumbnail(of imageID: String, in manager: EcosiaWallpaperManager) throws -> WallpaperThumbnail {
        WallpaperThumbnail(try XCTUnwrap(manager.catalog.image(withID: imageID)))
    }

    private func kenyaImage(in manager: EcosiaWallpaperManager) -> WallpaperManifestImage {
        manager.catalog.image(withID: "kenya")!
    }

    /// Kenya as a newer manifest would list it, with `files` on both phones and tablets.
    private func kenyaImage(in manager: EcosiaWallpaperManager, files: WallpaperImageFiles) -> WallpaperManifestImage {
        let kenya = kenyaImage(in: manager)
        return WallpaperManifestImage(id: kenya.id, title: kenya.title, thumbnail: kenya.thumbnail, phone: files, tablet: files)
    }

    // MARK: - Manifest

    func test_checkForUpdates_buildsTheCatalog() async {
        let manager = await loadedManager()

        XCTAssertEqual(manager.catalog.items.map(\.id), ["ecosia-projects", "abstract-nature", "winter-2026", "top-level-image"])
    }

    func test_checkForUpdates_newManifestVersionReplacesTheCatalog() async throws {
        let manager = await loadedManager()
        expireManifest(serving: try WallpaperFixtures.mockManifestData(replacing: "\"id\": \"kenya\"", with: "\"id\": \"nairobi\""))

        await manager.checkForUpdates()

        XCTAssertNil(manager.catalog.image(withID: "kenya"))
        XCTAssertNotNil(manager.catalog.image(withID: "nairobi"))
    }

    func test_catalog_followsAvailableDatesOnTheDeviceDay() async {
        let manager = await loadedManager()
        XCTAssertNotNil(manager.catalog.image(withID: "first-snow"))

        now = WallpaperFixtures.date("2027-01-01")
        manager.applicationDidBecomeActive()

        XCTAssertNil(manager.catalog.image(withID: "first-snow"))
    }

    func test_showsDebugAvailabilityFolders_addsAndRemovesTheTestFolders() async {
        let manager = await loadedManager()
        let hasDebugFolders = { manager.catalog.items.contains { $0.id.hasPrefix("debug_") } }
        XCTAssertFalse(hasDebugFolders())

        manager.showsDebugAvailabilityFolders = true
        XCTAssertTrue(hasDebugFolders())

        manager.showsDebugAvailabilityFolders = false
        XCTAssertFalse(hasDebugFolders())
    }

    // MARK: - Thumbnails

    func test_prefetchThumbnails_savesTheThumbnailsOfTheCatalog() async throws {
        let manager = await loadedManager()
        serveImage(kenyaThumbnail)
        serveImage(topLevelThumbnail)

        await manager.prefetchThumbnails()

        XCTAssertTrue(store.hasThumbnail(try thumbnail(of: "kenya", in: manager)))
        XCTAssertTrue(store.hasThumbnail(try thumbnail(of: "top-level-image", in: manager)))
    }

    func test_prefetchThumbnails_skipsBundledWallpapers() async {
        let manager = await loadedManager()

        await manager.prefetchThumbnails()

        XCTAssertEqual(requestCount(for: "abstract-nature/forest/mobile/forest_thumbnail.v1.webp"), 0)
    }

    func test_prefetchThumbnails_skipsWallpapersThatAreNotAvailableYet() async {
        let manager = await loadedManager()

        await manager.prefetchThumbnails()

        XCTAssertEqual(requestCount(for: "winter-2026/new-year/mobile/new-year_thumbnail.v1.webp"), 0)
    }

    func test_prefetchThumbnails_skipsSavedThumbnails() async {
        let manager = await loadedManager()
        serveImage(kenyaThumbnail)
        await manager.prefetchThumbnails()

        await manager.prefetchThumbnails()

        XCTAssertEqual(requestCount(for: kenyaThumbnail), 1)
    }

    func test_prefetchThumbnails_keepsGoingAfterAFailureAndRetriesItNextTime() async throws {
        let manager = await loadedManager()
        serveImage(topLevelThumbnail)
        await manager.prefetchThumbnails()
        XCTAssertFalse(store.hasThumbnail(try thumbnail(of: "kenya", in: manager)))
        XCTAssertTrue(store.hasThumbnail(try thumbnail(of: "top-level-image", in: manager)))

        serveImage(kenyaThumbnail)
        await manager.prefetchThumbnails()

        XCTAssertTrue(store.hasThumbnail(try thumbnail(of: "kenya", in: manager)))
    }

    func test_newThumbnailVersion_isDownloadedAndReplacesTheOldOne() async throws {
        let manager = await loadedManager()
        serveImage(kenyaThumbnail)
        await manager.prefetchThumbnails()
        let olderThumbnail = try thumbnail(of: "kenya", in: manager)
        let newerPath = "ecosia-projects/africa/kenya/mobile/kenya_thumbnail.v2.webp"
        serveImage(newerPath)
        expireManifest(serving: try WallpaperFixtures.mockManifestData(replacing: "kenya_thumbnail.v1", with: "kenya_thumbnail.v2"))
        await manager.checkForUpdates()

        await manager.prefetchThumbnails()

        XCTAssertEqual(requestCount(for: newerPath), 1)
        XCTAssertTrue(store.hasThumbnail(try thumbnail(of: "kenya", in: manager)))
        XCTAssertFalse(store.hasThumbnail(olderThumbnail))
    }

    func test_newManifest_removesTheThumbnailsOfWallpapersItNoLongerLists() async throws {
        let manager = await loadedManager()
        serveImage(kenyaThumbnail)
        await manager.prefetchThumbnails()
        let kenyaThumbnail = try thumbnail(of: "kenya", in: manager)
        expireManifest(serving: try WallpaperFixtures.mockManifestData(replacing: "\"id\": \"kenya\"", with: "\"id\": \"nairobi\""))

        await manager.checkForUpdates()

        XCTAssertFalse(store.hasThumbnail(kenyaThumbnail))
    }

    func test_applicationDidBecomeActive_prefetchesThumbnails() async {
        let manager = await loadedManager()
        serveImage(kenyaThumbnail)
        let prefetched = expectation(description: "Kenya's thumbnail requested")
        prefetched.assertForOverFulfill = false
        let kenyaThumbnailURL = WallpaperFixtures.url(kenyaThumbnail)
        session.onRequest = { url in
            if url == kenyaThumbnailURL { prefetched.fulfill() }
        }

        manager.applicationDidBecomeActive()

        await fulfillment(of: [prefetched], timeout: 5)
    }

    func test_thumbnailImage_showsASavedThumbnailWithoutDownloading() async throws {
        let manager = await loadedManager()
        let kenyaThumbnail = try thumbnail(of: "kenya", in: manager)
        store.thumbnails[kenyaThumbnail.fileName] = WallpaperFixtures.imageData

        let image = await manager.thumbnailImage(kenyaThumbnail)

        XCTAssertNotNil(image)
        XCTAssertEqual(requestCount(for: self.kenyaThumbnail), 0)
    }

    func test_thumbnailImage_downloadsAndSavesAMissingThumbnail() async throws {
        let manager = await loadedManager()
        serveImage(kenyaThumbnail)
        let kenyaThumbnail = try thumbnail(of: "kenya", in: manager)

        let image = await manager.thumbnailImage(kenyaThumbnail)

        XCTAssertNotNil(image)
        XCTAssertTrue(store.hasThumbnail(kenyaThumbnail))
    }

    func test_thumbnailImage_isNilWhenTheDownloadFails() async throws {
        let manager = await loadedManager()

        let image = await manager.thumbnailImage(try thumbnail(of: "kenya", in: manager))

        XCTAssertNil(image)
    }

    // MARK: - Selecting

    func test_select_onPhoneDownloadsOnlyThePortraitImageAndSetsTheWallpaper() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        serveImage(kenyaPhoneLandscape)

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertFalse(store.hasImage(named: kenya.landscapeID))
        XCTAssertEqual(requestCount(for: kenyaPhoneLandscape), 0)
        XCTAssertEqual(manager.downloadedFiles, .init(wallpaperID: "kenya", files: kenyaPhone))
    }

    func test_currentWallpaperID_startsFromTheStoreAndFollowsEachSelection() async throws {
        store.currentWallpaper = .ecosiaForest
        let manager = await loadedManager()
        XCTAssertEqual(manager.currentWallpaperID, "forest")

        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        XCTAssertEqual(manager.currentWallpaperID, "kenya")

        try manager.selectSolid()
        XCTAssertEqual(manager.currentWallpaperID, EcosiaSolidWallpaper.ID)
    }

    func test_select_ignoresTheManifestLogoTextColor() async throws {
        let manager = try await managerShowingKenya()

        XCTAssertNotNil(kenyaImage(in: manager).logoTextColor)
        XCTAssertNil(store.currentWallpaper.logoTextColor)
    }

    func test_select_onTabletDownloadsTheTabletImages() async throws {
        _ = try await managerShowingKenya(device: .tablet)

        XCTAssertEqual(requestCount(for: kenyaTablet.portrait), 1)
        XCTAssertEqual(requestCount(for: try XCTUnwrap(kenyaTablet.landscape)), 1)
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertTrue(store.hasImage(named: kenya.landscapeID))
        XCTAssertEqual(store.currentWallpaper.id, "kenya")
    }

    func test_select_failedDownloadKeepsTheCurrentWallpaper() async {
        let manager = await loadedManager()
        store.currentWallpaper = .ecosiaForest

        do {
            try await manager.select(kenyaImage(in: manager))
            XCTFail("Expected the missing image to fail the selection")
        } catch {}

        XCTAssertEqual(store.currentWallpaper.id, "forest")
        XCTAssertFalse(store.hasImage(named: kenya.portraitID))
    }

    func test_select_failedImageWriteKeepsThePreviousImages() async throws {
        let manager = try await managerShowingKenya(device: .tablet)
        let previousImages = store.images
        let newerFiles = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_tablet_portrait.v2.webp",
                                             landscape: "ecosia-projects/africa/kenya/mobile/kenya_tablet_landscape.v2.webp")
        serveImages(newerFiles)
        store.stageImagesError = CocoaError(.fileWriteOutOfSpace)

        do {
            try await manager.select(kenyaImage(in: manager, files: newerFiles))
            XCTFail("Expected the failed write to fail the selection")
        } catch {}

        XCTAssertEqual(store.images, previousImages)
        XCTAssertEqual(manager.downloadedFiles?.files, kenyaTablet)
    }

    func test_select_versionWithoutALandscapeImageRemovesThePreviousOne() async throws {
        let manager = try await managerShowingKenya(device: .tablet)
        let portraitOnly = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_tablet_portrait.v2.webp")
        serveImages(portraitOnly)

        try await manager.select(kenyaImage(in: manager, files: portraitOnly))

        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertFalse(store.hasImage(named: kenya.landscapeID))
    }

    func test_select_bundledWallpaperDoesNotDownload() async throws {
        let manager = await loadedManager()

        try await manager.select(manager.catalog.image(withID: "forest")!)

        XCTAssertEqual(store.currentWallpaper, .ecosiaForest)
        XCTAssertEqual(session.requestedURLs, [WallpaperFixtures.manifestURL])
        XCTAssertNil(manager.downloadedFiles)
    }

    func test_select_pickingTheCurrentWallpaperAgainDoesNotDownload() async throws {
        let manager = try await managerShowingKenya(device: .tablet)

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(requestCount(for: kenyaTablet.portrait), 1)
        XCTAssertEqual(requestCount(for: try XCTUnwrap(kenyaTablet.landscape)), 1)
        XCTAssertEqual(store.setCurrentWallpaperCallCount, 1)
    }

    func test_select_pickingTheCurrentWallpaperAgainDownloadsMissingImages() async throws {
        let manager = try await managerShowingKenya(device: .tablet)
        store.images[kenya.landscapeID] = nil

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(requestCount(for: try XCTUnwrap(kenyaTablet.landscape)), 2)
        XCTAssertTrue(store.hasImage(named: kenya.landscapeID))
    }

    func test_select_pickingTheCurrentWallpaperAgainDownloadsANewImageVersion() async throws {
        let manager = try await managerShowingKenya()
        let newerFiles = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v3.webp")
        serveImages(newerFiles)

        try await manager.select(kenyaImage(in: manager, files: newerFiles))

        XCTAssertEqual(requestCount(for: newerFiles.portrait), 1)
        XCTAssertEqual(manager.downloadedFiles?.files, newerFiles)
    }

    func test_select_pickingTheCurrentWallpaperDuringAnotherDownloadKeepsTheCurrentOne() async throws {
        let manager = try await managerShowingKenya()
        let spain = try XCTUnwrap(manager.catalog.image(withID: "spain"))
        let kenyaAgain = kenyaImage(in: manager)
        serveImages(spain.files(for: .phone))
        let spainPortraitURL = WallpaperFixtures.url(spain.files(for: .phone).portrait)
        session.onRequest = { @MainActor url in
            guard url == spainPortraitURL else { return }
            do {
                try await manager.select(kenyaAgain)
            } catch {
                XCTFail("Picking the current wallpaper again failed: \(error)")
            }
        }

        let spainResult = await Task { try await manager.select(spain) }.result

        XCTAssertThrowsError(try spainResult.get()) { XCTAssertTrue($0 is CancellationError) }
        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(manager.downloadedFiles?.files, kenyaPhone)
    }

    func test_selectSolid_storesItsOwnID() throws {
        let manager = makeManager()

        try manager.selectSolid()

        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
    }

    func test_select_keepsTheImagesOfThePreviousWallpaper() async throws {
        let manager = try await managerShowingKenya()

        try manager.selectSolid()

        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertNil(manager.downloadedFiles)
    }

    func test_select_pickingAPreviousWallpaperAgainNeedsNoDownload() async throws {
        let manager = try await managerShowingKenya()
        try manager.selectSolid()
        // Offline.
        session.respond(to: WallpaperFixtures.url(kenyaPhone.portrait), with: Data(), status: 503)

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(requestCount(for: kenyaPhone.portrait), 1)
        XCTAssertEqual(manager.downloadedFiles, .init(wallpaperID: "kenya", files: kenyaPhone))
    }

    func test_select_keepsTheImagesOfEveryDownloadedWallpaper() async throws {
        let manager = try await managerShowingKenya()
        let laterPicks = try ["ethiopia", "spain", "north-america-photo", "snowy-forest", "top-level-image"].map {
            try XCTUnwrap(manager.catalog.image(withID: $0))
        }

        for image in laterPicks {
            serveImages(image.files(for: .phone))
            try await manager.select(image)
        }

        XCTAssertEqual(store.downloadedWallpapers.map(\.wallpaperID), laterPicks.reversed().map(\.id) + ["kenya"])
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        for image in laterPicks {
            let wallpaper = Wallpaper(id: image.id, textColor: nil, cardColor: nil, logoTextColor: nil)
            XCTAssertTrue(store.hasImage(named: wallpaper.portraitID), image.id)
        }
    }

    func test_newManifest_removesTheImagesOfADownloadedWallpaperItNoLongerLists() async throws {
        let manager = try await managerShowingKenya()
        let spain = try XCTUnwrap(manager.catalog.image(withID: "spain"))
        serveImages(spain.files(for: .phone))
        try await manager.select(spain)
        expireManifest(serving: try WallpaperFixtures.mockManifestData(replacing: "\"id\": \"kenya\"", with: "\"id\": \"nairobi\""))

        await manager.checkForUpdates()

        XCTAssertFalse(store.hasImage(named: kenya.portraitID))
        XCTAssertEqual(store.downloadedWallpapers.map(\.wallpaperID), ["spain"])
    }

    func test_newManifest_keepsTheImagesOfTheWallpaperOnScreenWhenItNoLongerListsIt() async throws {
        let manager = try await managerShowingKenya()
        expireManifest(serving: try WallpaperFixtures.mockManifestData(replacing: "\"id\": \"kenya\"", with: "\"id\": \"nairobi\""))

        await manager.checkForUpdates()

        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertEqual(store.downloadedWallpapers.map(\.wallpaperID), ["kenya"])
    }

    func test_select_pickingAnotherWallpaperDuringADownloadKeepsTheLaterPick() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        let kenyaPortraitURL = WallpaperFixtures.url(kenyaPhone.portrait)
        session.onRequest = { @MainActor url in
            guard url == kenyaPortraitURL else { return }
            do {
                try manager.selectSolid()
            } catch {
                XCTFail("Selecting solid failed: \(error)")
            }
        }

        let kenyaResult = await Task { try await manager.select(kenyaImage(in: manager)) }.result

        XCTAssertThrowsError(try kenyaResult.get())
        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
        XCTAssertFalse(store.hasImage(named: kenya.portraitID))
        XCTAssertNil(manager.downloadedFiles)
        XCTAssertTrue(store.stagedImages.isEmpty)
    }

    func test_select_failedDownloadOfAReplacedPickIsCancelled() async throws {
        let manager = await loadedManager()
        let kenyaPortraitURL = WallpaperFixtures.url(kenyaPhone.portrait)
        session.onRequest = { @MainActor url in
            guard url == kenyaPortraitURL else { return }
            do {
                try manager.selectSolid()
            } catch {
                XCTFail("Selecting solid failed: \(error)")
            }
        }

        let kenyaResult = await Task { try await manager.select(kenyaImage(in: manager)) }.result

        XCTAssertThrowsError(try kenyaResult.get()) { XCTAssertTrue($0 is CancellationError) }
        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
    }

    func test_select_pickingTheSameWallpaperAgainDuringADownloadKeepsTheLaterImages() async throws {
        let manager = await loadedManager()
        let olderKenya = kenyaImage(in: manager)
        let newerFiles = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v3.webp")
        let newerKenya = kenyaImage(in: manager, files: newerFiles)
        serveImages(kenyaPhone)
        serveImages(newerFiles)
        let olderPortraitURL = WallpaperFixtures.url(kenyaPhone.portrait)
        session.onRequest = { @MainActor url in
            guard url == olderPortraitURL else { return }
            do {
                try await manager.select(newerKenya)
            } catch {
                XCTFail("Selecting the newer images failed: \(error)")
            }
        }

        let olderResult = await Task { try await manager.select(olderKenya) }.result

        XCTAssertThrowsError(try olderResult.get())
        XCTAssertEqual(manager.downloadedFiles?.files, newerFiles)
        XCTAssertTrue(store.stagedImages.isEmpty)
    }

    // MARK: - Downloaded images

    func test_newImageVersion_isDownloadedWithoutChangingTheWallpaperOnScreen() async throws {
        let manager = try await managerShowingKenya()
        let setCount = store.setCurrentWallpaperCallCount
        serveImage(kenyaPhonePortraitV3)
        expireManifest(serving: try kenyaPortraitV3ManifestData())

        await manager.checkForUpdates()

        XCTAssertTrue(session.requestedURLs.contains(WallpaperFixtures.url(kenyaPhonePortraitV3)))
        XCTAssertEqual(manager.downloadedFiles?.files.portrait, kenyaPhonePortraitV3)
        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(store.setCurrentWallpaperCallCount, setCount)
    }

    func test_newImageVersion_failedDownloadKeepsTheLastGoodImages() async throws {
        let manager = try await managerShowingKenya()
        expireManifest(serving: try kenyaPortraitV3ManifestData())

        await manager.checkForUpdates()

        XCTAssertEqual(manager.downloadedFiles?.files.portrait, kenyaPhone.portrait)
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
    }

    func test_newImageVersion_withoutALandscapeImageRemovesTheOldOneOnTablets() async throws {
        let manager = try await managerShowingKenya(device: .tablet)
        let landscape = try XCTUnwrap(kenyaTablet.landscape)
        expireManifest(serving: try WallpaperFixtures.mockManifestData(replacing: "\"\(landscape)\"", with: "null"))

        await manager.checkForUpdates()

        XCTAssertEqual(manager.downloadedFiles?.files, WallpaperImageFiles(portrait: kenyaTablet.portrait))
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertFalse(store.hasImage(named: kenya.landscapeID))
    }

    func test_unchangedImages_areNotDownloadedAgain() async throws {
        let manager = try await managerShowingKenya()
        let requestCount = session.requestedURLs.count
        expireManifest()

        await manager.checkForUpdates()

        XCTAssertEqual(session.requestedURLs.count, requestCount + 1)
    }

    func test_removedWallpaper_keepsShowingWhileItsImagesExist() async throws {
        let manager = try await managerShowingKenya()
        expireManifest(serving: emptyManifestData)

        await manager.checkForUpdates()

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
    }

    func test_removedWallpaper_withMissingImagesFallsBackToForest() async throws {
        let manager = try await managerShowingKenya()
        expireManifest(serving: emptyManifestData)
        await manager.checkForUpdates()
        store.images = [:]

        await manager.refreshDownloadedImages()

        XCTAssertEqual(store.currentWallpaper, .ecosiaForest)
    }

    func test_removedWallpaper_withOnlyItsPortraitImageKeepsShowingOnTablets() async throws {
        let manager = try await managerShowingKenya(device: .tablet)
        expireManifest(serving: emptyManifestData)
        await manager.checkForUpdates()
        store.images[kenya.landscapeID] = nil

        await manager.refreshDownloadedImages()

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
    }

    func test_missingImages_ofAWallpaperStillInTheManifestAreDownloadedAgain() async throws {
        let manager = try await managerShowingKenya()
        store.images = [:]

        await manager.refreshDownloadedImages()

        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertEqual(store.currentWallpaper.id, "kenya")
    }

    func test_refresh_discardsADownloadFinishingAfterTheUserPickedAnotherWallpaper() async throws {
        let manager = try await managerShowingKenya()
        serveImage(kenyaPhonePortraitV3)
        expireManifest(serving: try kenyaPortraitV3ManifestData())
        let forest = try XCTUnwrap(manager.catalog.image(withID: "forest"))
        let newPortraitURL = WallpaperFixtures.url(kenyaPhonePortraitV3)
        session.onRequest = { @MainActor url in
            guard url == newPortraitURL else { return }
            do {
                try await manager.select(forest)
            } catch {
                XCTFail("Selecting forest failed: \(error)")
            }
        }

        await manager.checkForUpdates()

        XCTAssertEqual(store.currentWallpaper.id, "forest")
        XCTAssertNil(manager.downloadedFiles)
        XCTAssertEqual(store.downloadedWallpapers, [.init(wallpaperID: "kenya", files: kenyaPhone)])
        XCTAssertTrue(store.stagedImages.isEmpty)
    }

    func test_refresh_discardsADownloadFinishingAfterTheUserPickedTheSameWallpaperWithNewerImages() async throws {
        let manager = try await managerShowingKenya()
        serveImage(kenyaPhonePortraitV3)
        expireManifest(serving: try kenyaPortraitV3ManifestData())
        let newerFiles = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v4.webp")
        let olderKenya = kenyaImage(in: manager)
        let newerKenya = WallpaperManifestImage(id: olderKenya.id, title: olderKenya.title, thumbnail: olderKenya.thumbnail, phone: newerFiles)
        serveImages(newerFiles)
        let refreshPortraitURL = WallpaperFixtures.url(kenyaPhonePortraitV3)
        session.onRequest = { @MainActor url in
            guard url == refreshPortraitURL else { return }
            do {
                try await manager.select(newerKenya)
            } catch {
                XCTFail("Selecting the newer images failed: \(error)")
            }
        }

        await manager.checkForUpdates()

        XCTAssertEqual(manager.downloadedFiles?.files, newerFiles)
    }

    func test_refresh_runsOneAtATime() async throws {
        let manager = try await managerShowingKenya()
        store.images = [:]
        let kenyaPortraitURL = WallpaperFixtures.url(kenyaPhone.portrait)
        session.onRequest = { @MainActor [unowned self] url in
            guard url == kenyaPortraitURL else { return }
            self.refreshStartedDuringADownload = Task { await manager.refreshDownloadedImages() }
        }

        await manager.refreshDownloadedImages()
        await refreshStartedDuringADownload?.value

        XCTAssertEqual(requestCount(for: kenyaPhone.portrait), 2)
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
    }

    func test_refresh_startedDuringARunningOneRunsAfterItWithTheNewerManifest() async throws {
        let manager = try await managerShowingKenya()
        store.images = [:]
        serveImage(kenyaPhonePortraitV3)
        let newerManifest = try kenyaPortraitV3ManifestData()
        let kenyaPortraitURL = WallpaperFixtures.url(kenyaPhone.portrait)
        session.onRequest = { @MainActor [unowned self] url in
            guard url == kenyaPortraitURL else { return }
            self.expireManifest(serving: newerManifest)
            self.refreshStartedDuringADownload = Task { await manager.checkForUpdates() }
        }

        await manager.refreshDownloadedImages()
        await refreshStartedDuringADownload?.value

        XCTAssertEqual(manager.downloadedFiles?.files.portrait, kenyaPhonePortraitV3)
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
    }

    // MARK: - Defaults

    func test_saveDefault_withoutAWallpaperSavesForest() {
        makeManager().saveDefaultWallpaperIfNeeded()

        XCTAssertEqual(store.currentWallpaper, .ecosiaForest)
    }

    func test_saveDefault_keepsADownloadedWallpaper() async throws {
        let manager = try await managerShowingKenya()

        manager.saveDefaultWallpaperIfNeeded()

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(store.setCurrentWallpaperCallCount, 1)
    }

    func test_saveDefault_keepsSolid() throws {
        let manager = makeManager()
        try manager.selectSolid()

        manager.saveDefaultWallpaperIfNeeded()

        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
    }

    func test_saveDefault_replacesAStoredFirefoxWallpaper() {
        store.currentWallpaper = .baseWallpaper
        store.hasStoredWallpaper = true

        makeManager().saveDefaultWallpaperIfNeeded()

        XCTAssertEqual(store.currentWallpaper, .ecosiaForest)
    }
}
