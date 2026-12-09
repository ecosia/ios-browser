// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import XCTest
@testable import Client
@testable import Ecosia

@MainActor
final class EcosiaWallpaperManagerTests: XCTestCase {

    private let session = MockWallpaperSession()
    private let store = MockEcosiaWallpaperStore()
    private let suiteName = "EcosiaWallpaperManagerTests-\(UUID().uuidString)"
    private lazy var userDefaults = UserDefaults(suiteName: suiteName)!
    private lazy var manifestFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
        .appendingPathComponent("ios.v1.json")
    private var now = WallpaperFixtures.date()

    private let kenyaPhone = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v2.webp")
    private let kenyaPhoneLandscape = "ecosia-projects/africa/kenya/mobile/kenya_phone_landscape.v1.webp"
    private let kenyaTablet = WallpaperImageFiles(portrait: "ecosia-projects/africa/kenya/mobile/kenya_tablet_portrait.v1.webp",
                                                  landscape: "ecosia-projects/africa/kenya/mobile/kenya_tablet_landscape.v1.webp")
    private let kenya = Wallpaper(id: "kenya", textColor: nil, cardColor: nil, logoTextColor: nil)
    private var mockManifestData = Data()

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
                                      userDefaults: userDefaults,
                                      device: device,
                                      now: { [unowned self] in self.now })
    }

    private func serveManifest(_ data: Data? = nil, status: Int = 200) {
        session.respond(to: WallpaperFixtures.manifestURL, with: data ?? mockManifestData, status: status)
    }

    private func serveImages(_ files: WallpaperImageFiles) {
        session.respondWithImage(to: files.portrait)
        if let landscape = files.landscape {
            session.respondWithImage(to: landscape)
        }
    }

    private func loadedManager() async -> EcosiaWallpaperManager {
        serveManifest()
        let manager = makeManager()
        await manager.checkForUpdates()
        return manager
    }

    private func kenyaImage(in manager: EcosiaWallpaperManager) -> WallpaperManifestImage {
        manager.catalog.image(withID: "kenya")!
    }

    // MARK: - Manifest

    func test_checkForUpdates_buildsTheCatalog() async {
        let manager = await loadedManager()

        XCTAssertEqual(manager.catalog.items.map(\.id), ["ecosia-projects", "abstract-nature", "winter-2026", "top-level-image"])
    }

    func test_init_loadsTheSavedManifestWithoutNetwork() async {
        _ = await loadedManager()

        let relaunched = makeManager()

        XCTAssertNotNil(relaunched.catalog.image(withID: "kenya"))
    }

    func test_checkForUpdates_emptyManifestIsASuccessAndHidesEverything() async {
        let manager = await loadedManager()
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        serveManifest(Data(#"{"items": []}"#.utf8))

        await manager.checkForUpdates()

        XCTAssertEqual(manager.catalog, .empty)
    }

    func test_checkForUpdates_newManifestVersionReplacesTheCatalogAndIsKeptForTheNextLaunch() async throws {
        let manager = await loadedManager()
        serveManifest(try WallpaperFixtures.mockManifestData(replacing: "\"id\": \"kenya\"", with: "\"id\": \"nairobi\""))
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)

        await manager.checkForUpdates()

        XCTAssertNil(manager.catalog.image(withID: "kenya"))
        XCTAssertNotNil(manager.catalog.image(withID: "nairobi"))
        XCTAssertNotNil(makeManager().catalog.image(withID: "nairobi"))
    }

    func test_catalog_followsAvailableDatesOnTheDeviceDay() async {
        let manager = await loadedManager()
        XCTAssertNotNil(manager.catalog.image(withID: "first-snow"))

        now = WallpaperFixtures.date("2027-01-01")
        manager.applicationDidBecomeActive(installType: .upgrade)

        XCTAssertNil(manager.catalog.image(withID: "first-snow"))
    }

    func test_showsDebugAvailabilityFolders_addsTheFoldersAvailableToday() async {
        let manager = await loadedManager()

        manager.showsDebugAvailabilityFolders = true

        let debugIDs = manager.catalog.items.map(\.id).filter { $0.hasPrefix("debug_") }
        XCTAssertEqual(debugIDs, ["debug_shown_today_only", "debug_shown_from_yesterday", "debug_shown_until_tomorrow"])
    }

    // MARK: - Selecting

    func test_select_onPhoneDownloadsOnlyThePortraitImageAndSetsTheWallpaper() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        session.respondWithImage(to: kenyaPhoneLandscape)

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(manager.currentWallpaperID, "kenya")
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertFalse(store.hasImage(named: kenya.landscapeID))
        XCTAssertEqual(session.requestCount(for: kenyaPhoneLandscape), 0)
        XCTAssertEqual(manager.downloadedFiles, .init(wallpaperID: "kenya", files: kenyaPhone))
    }

    func test_select_usesTheManifestLogoTextColor() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(store.currentWallpaper.logoTextColor, UIColor(rgb: 0xE8F5E9))
    }

    func test_select_withAnInvalidManifestLogoTextColorUsesTheDefaultLogoColor() async throws {
        let manager = await loadedManager()
        let ethiopia = try XCTUnwrap(manager.catalog.image(withID: "ethiopia"))
        serveImages(ethiopia.phone)

        try await manager.select(ethiopia)

        XCTAssertEqual(store.currentWallpaper.id, "ethiopia")
        XCTAssertNil(store.currentWallpaper.logoTextColor)
    }

    func test_select_onTabletDownloadsTheTabletImages() async throws {
        serveManifest()
        let manager = makeManager(device: .tablet)
        await manager.checkForUpdates()
        serveImages(kenyaTablet)

        try await manager.select(kenyaImage(in: manager))

        XCTAssertEqual(session.requestCount(for: kenyaTablet.portrait), 1)
        XCTAssertEqual(session.requestCount(for: try XCTUnwrap(kenyaTablet.landscape)), 1)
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

    func test_select_rejectsADownloadThatIsNotAnImage() async {
        let manager = await loadedManager()
        session.respond(to: WallpaperFixtures.url(kenyaPhone.portrait), with: Data("<html>".utf8))

        do {
            try await manager.select(kenyaImage(in: manager))
            XCTFail("Expected a non-image download to fail the selection")
        } catch {}

        XCTAssertEqual(store.setCurrentWallpaperCallCount, 0)
    }

    func test_select_bundledWallpaperDoesNotDownload() async throws {
        let manager = await loadedManager()

        try await manager.select(manager.catalog.image(withID: "forest")!)

        XCTAssertEqual(store.currentWallpaper, .ecosiaForest)
        XCTAssertEqual(session.requestedURLs, [WallpaperFixtures.manifestURL])
        XCTAssertNil(manager.downloadedFiles)
    }

    func test_selectSolid_storesItsOwnID() throws {
        let manager = makeManager()

        try manager.selectSolid()

        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
        XCTAssertEqual(manager.currentWallpaperID, EcosiaSolidWallpaper.ID)
    }

    func test_select_removesTheImagesOfThePreviousWallpaper() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))

        try manager.selectSolid()

        XCTAssertFalse(store.hasImage(named: kenya.portraitID))
        XCTAssertNil(manager.downloadedFiles)
    }

    func test_select_pickingAnotherWallpaperDuringADownloadKeepsTheLaterPick() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        session.holdResponses(to: kenyaPhone.portrait)
        let kenyaSelection = Task { try await manager.select(kenyaImage(in: manager)) }
        await session.waitForRequest(to: kenyaPhone.portrait)

        try manager.selectSolid()
        session.releaseHeldResponses()
        let kenyaResult = await kenyaSelection.result

        XCTAssertThrowsError(try kenyaResult.get())
        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
        XCTAssertEqual(manager.currentWallpaperID, EcosiaSolidWallpaper.ID)
        XCTAssertFalse(store.hasImage(named: kenya.portraitID))
        XCTAssertNil(manager.downloadedFiles)
    }

    // MARK: - Downloaded images

    func test_newImageVersion_isDownloadedWithoutChangingTheWallpaperOnScreen() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        let setCount = store.setCurrentWallpaperCallCount
        let newPortrait = "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v3.webp"
        session.respondWithImage(to: newPortrait)
        serveManifest(try WallpaperFixtures.mockManifestData(replacing: "kenya_phone_portrait.v2", with: "kenya_phone_portrait.v3"))
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)

        await manager.checkForUpdates()

        XCTAssertTrue(session.requestedURLs.contains(WallpaperFixtures.url(newPortrait)))
        XCTAssertEqual(manager.downloadedFiles?.files.portrait, newPortrait)
        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(store.setCurrentWallpaperCallCount, setCount)
    }

    func test_newImageVersion_failedDownloadKeepsTheLastGoodImages() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        serveManifest(try WallpaperFixtures.mockManifestData(replacing: "kenya_phone_portrait.v2", with: "kenya_phone_portrait.v3"))
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)

        await manager.checkForUpdates()

        XCTAssertEqual(manager.downloadedFiles?.files.portrait, kenyaPhone.portrait)
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
    }

    func test_unchangedImages_areNotDownloadedAgain() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        let requestCount = session.requestedURLs.count
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)

        await manager.checkForUpdates()

        XCTAssertEqual(session.requestedURLs.count, requestCount + 1)
    }

    func test_removedWallpaper_keepsShowingWhileItsImagesExist() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        serveManifest(Data(#"{"items": []}"#.utf8))
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)

        await manager.checkForUpdates()

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
    }

    func test_removedWallpaper_withMissingImagesFallsBackToTheDefault() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        serveManifest(Data(#"{"items": []}"#.utf8))
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        await manager.checkForUpdates()
        store.images = [:]

        await manager.refreshDownloadedImages()

        XCTAssertEqual(store.currentWallpaper, .ecosiaExistingUserDefault)
    }

    func test_missingImages_ofAWallpaperStillInTheManifestAreDownloadedAgain() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        store.images = [:]

        await manager.refreshDownloadedImages()

        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
        XCTAssertEqual(store.currentWallpaper.id, "kenya")
    }

    func test_refresh_discardsADownloadFinishingAfterTheUserPickedAnotherWallpaper() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        let newPortrait = "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v3.webp"
        session.respondWithImage(to: newPortrait)
        session.holdResponses(to: newPortrait)
        serveManifest(try WallpaperFixtures.mockManifestData(replacing: "kenya_phone_portrait.v2", with: "kenya_phone_portrait.v3"))
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)
        let update = Task { await manager.checkForUpdates() }
        await session.waitForRequest(to: newPortrait)

        try await manager.select(manager.catalog.image(withID: "forest")!)
        session.releaseHeldResponses()
        await update.value

        XCTAssertEqual(store.currentWallpaper.id, "forest")
        XCTAssertNil(manager.downloadedFiles)
        XCTAssertFalse(store.hasImage(named: kenya.portraitID))
    }

    func test_refresh_runsOneAtATime() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))
        store.images = [:]
        session.holdResponses(to: kenyaPhone.portrait)
        let firstRefresh = Task { await manager.refreshDownloadedImages() }
        await session.waitForRequest(to: kenyaPhone.portrait)

        await manager.refreshDownloadedImages()
        session.releaseHeldResponses()
        await firstRefresh.value

        XCTAssertEqual(session.requestCount(for: kenyaPhone.portrait), 2)
        XCTAssertTrue(store.hasImage(named: kenya.portraitID))
    }

    // MARK: - Defaults

    func test_saveDefault_freshInstallGetsTheNewUserDefault() {
        makeManager().saveDefaultWallpaperIfNeeded(installType: .fresh)

        XCTAssertEqual(store.currentWallpaper, .ecosiaNewUserDefault)
    }

    func test_saveDefault_upgradeGetsTheExistingUserDefault() {
        makeManager().saveDefaultWallpaperIfNeeded(installType: .upgrade)

        XCTAssertEqual(store.currentWallpaper, .ecosiaExistingUserDefault)
    }

    func test_saveDefault_keepsADownloadedWallpaper() async throws {
        let manager = await loadedManager()
        serveImages(kenyaPhone)
        try await manager.select(kenyaImage(in: manager))

        manager.saveDefaultWallpaperIfNeeded(installType: .fresh)

        XCTAssertEqual(store.currentWallpaper.id, "kenya")
        XCTAssertEqual(store.setCurrentWallpaperCallCount, 1)
    }

    func test_saveDefault_keepsSolid() throws {
        let manager = makeManager()
        try manager.selectSolid()

        manager.saveDefaultWallpaperIfNeeded(installType: .upgrade)

        XCTAssertEqual(store.currentWallpaper.id, EcosiaSolidWallpaper.ID)
    }

    func test_saveDefault_replacesAStoredFirefoxWallpaper() {
        store.currentWallpaper = .baseWallpaper
        store.hasStoredWallpaper = true

        makeManager().saveDefaultWallpaperIfNeeded(installType: .upgrade)

        XCTAssertEqual(store.currentWallpaper, .ecosiaExistingUserDefault)
    }
}
