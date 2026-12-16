// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

@MainActor
final class FirefoxWallpaperStoreTests: XCTestCase {

    private let store = FirefoxWallpaperStore()
    private let filePaths = WallpaperFilePathProvider(with: FileManager.default)
    /// Without a portrait or landscape suffix, the name is also the image's folder.
    private var imageName = ""

    override func setUp() {
        super.setUp()
        imageName = "firefoxWallpaperStoreTests\(UUID().uuidString)"
    }

    override func tearDown() {
        if let folder = filePaths.folderPath(forKey: imageName) {
            try? FileManager.default.removeItem(at: folder)
        }
        super.tearDown()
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

    func test_discardImages_removesTheStagedFiles() async throws {
        let staged = try await store.stageImages([WallpaperImageUpdate(name: imageName, data: Data("new".utf8))])
        let fileURL = try XCTUnwrap(staged.first?.fileURL)

        store.discardImages(staged)

        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertNil(storedData)
    }
}
