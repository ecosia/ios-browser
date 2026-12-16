// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client
@testable import Ecosia

@MainActor
final class EcosiaWallpaperDiskStoreTests: XCTestCase {

    private let suiteName = "EcosiaWallpaperDiskStoreTests-\(UUID().uuidString)"
    private lazy var thumbnailsDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
    private lazy var store = EcosiaWallpaperDiskStore(userDefaults: UserDefaults(suiteName: suiteName)!,
                                                      thumbnailsDirectory: thumbnailsDirectory)
    private let filePaths = WallpaperFilePathProvider(with: FileManager.default)
    /// Without a portrait or landscape suffix, the name is also the image's folder and wallpaper ID.
    private var imageName = ""

    override func setUp() {
        super.setUp()
        imageName = "ecosiaWallpaperDiskStoreTests\(UUID().uuidString)"
    }

    override func tearDown() {
        if let folder = filePaths.folderPath(forKey: imageName) {
            try? FileManager.default.removeItem(at: folder)
        }
        try? FileManager.default.removeItem(at: thumbnailsDirectory)
        UserDefaults().removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func thumbnail(_ id: String, version: Int = 1) -> WallpaperThumbnail {
        WallpaperThumbnail(WallpaperManifestImage(id: id,
                                                  title: id,
                                                  thumbnail: "\(id)/mobile/\(id)_thumbnail.v\(version).webp",
                                                  phone: WallpaperImageFiles(portrait: "\(id)_phone_portrait.v1.webp")))
    }

    private func download(_ id: String) -> DownloadedWallpaper {
        DownloadedWallpaper(wallpaperID: id, files: WallpaperImageFiles(portrait: "\(id)_phone_portrait.v1.webp"))
    }

    private var storedData: Data? {
        filePaths.imagePathWith(name: imageName).flatMap { try? Data(contentsOf: $0) }
    }

    func test_replaceImages_storesANewImage() async throws {
        let staged = try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("new".utf8))])

        try store.replaceImages(with: staged)

        XCTAssertEqual(storedData, Data("new".utf8))
    }

    func test_replaceImages_replacesAStoredImage() async throws {
        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("old".utf8))]))
        let staged = try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("new".utf8))])

        try store.replaceImages(with: staged)

        XCTAssertEqual(storedData, Data("new".utf8))
    }

    func test_replaceImages_removesAnImageStagedWithoutData() async throws {
        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("old".utf8))]))

        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: nil)]))

        XCTAssertNil(storedData)
    }

    func test_replaceImages_removingAMissingImageSucceeds() async throws {
        let staged = try await store.stageImages([WallpaperImageUpdate(name: imageName, data: nil)])

        XCTAssertNoThrow(try store.replaceImages(with: staged))
    }

    func test_replaceImages_failedReplacementRestoresThePreviousImages() async throws {
        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("old".utf8))]))
        var staged = try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("new".utf8))])
        // A staged file that has gone missing makes the second replacement fail; the landscape image shares the portrait's folder.
        let missingFile = FileManager.default.temporaryDirectory.appendingPathComponent("missing-\(UUID().uuidString)")
        staged.append(StagedWallpaperImage(name: imageName + WallpaperFilenameIdentifiers.landscape, fileURL: missingFile))

        XCTAssertThrowsError(try store.replaceImages(with: staged))

        XCTAssertEqual(storedData, Data("old".utf8))
        let folder = try XCTUnwrap(filePaths.folderPath(forKey: imageName))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [imageName])
    }

    func test_replaceImages_removingAnImageLeavesNoPreviousFile() async throws {
        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("old".utf8))]))

        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: nil)]))

        let folder = try XCTUnwrap(filePaths.folderPath(forKey: imageName))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
    }

    func test_discardImages_removesTheStagedFiles() async throws {
        let staged = try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("new".utf8))])
        let fileURL = try XCTUnwrap(staged.first?.fileURL)

        store.discardImages(staged)

        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertNil(storedData)
    }

    // MARK: - Downloads

    func test_rememberDownload_putsTheLatestFirstWithoutDuplicates() {
        store.rememberDownload(download("kenya"))
        store.rememberDownload(download("spain"))

        store.rememberDownload(download("kenya"))

        XCTAssertEqual(store.downloadedWallpapers, [download("kenya"), download("spain")])
    }

    func test_removeDownloads_removesTheRecordsAndImagesOfTheOthers() async throws {
        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("image".utf8))]))
        store.rememberDownload(download(imageName))
        store.rememberDownload(download("kept"))

        store.removeDownloads(exceptOfWallpaperIDs: ["kept"])

        XCTAssertEqual(store.downloadedWallpapers, [download("kept")])
        XCTAssertFalse(store.hasImage(named: imageName))
    }

    func test_removeDownloads_keepsTheRecordsAndImagesOfTheGivenWallpapers() async throws {
        try store.replaceImages(with: try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("image".utf8))]))
        store.rememberDownload(download(imageName))

        store.removeDownloads(exceptOfWallpaperIDs: [imageName])

        XCTAssertEqual(store.downloadedWallpapers, [download(imageName)])
        XCTAssertTrue(store.hasImage(named: imageName))
    }

    // MARK: - Thumbnails

    func test_saveThumbnail_savesItInTheThumbnailsDirectory() async throws {
        try await store.saveThumbnail(WallpaperFixtures.imageData, for: thumbnail("kenya"))

        XCTAssertTrue(store.hasThumbnail(thumbnail("kenya")))
        XCTAssertNotNil(store.thumbnailImage(thumbnail("kenya")))
        XCTAssertTrue(FileManager.default.fileExists(atPath: thumbnailsDirectory.appendingPathComponent("kenya_kenya_thumbnail.v1.webp").path))
    }

    func test_hasThumbnail_isFalseForANewVersion() async throws {
        try await store.saveThumbnail(WallpaperFixtures.imageData, for: thumbnail("kenya"))

        XCTAssertFalse(store.hasThumbnail(thumbnail("kenya", version: 2)))
    }

    func test_removeThumbnails_removesAllButTheGivenThumbnails() async throws {
        try await store.saveThumbnail(WallpaperFixtures.imageData, for: thumbnail("kenya"))
        try await store.saveThumbnail(WallpaperFixtures.imageData, for: thumbnail("spain"))

        store.removeThumbnails(exceptOf: [thumbnail("spain")])

        XCTAssertFalse(store.hasThumbnail(thumbnail("kenya")))
        XCTAssertTrue(store.hasThumbnail(thumbnail("spain")))
    }
}
