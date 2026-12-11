// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class EcosiaWallpaperCatalogTests: XCTestCase {

    private let utc = TimeZone(identifier: "UTC")!
    private var mockManifest = WallpaperManifest(items: [])

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockManifest = try WallpaperFixtures.mockManifest
    }

    override func tearDown() {
        mockManifest = WallpaperManifest(items: [])
        super.tearDown()
    }

    private func catalog(on day: String, manifest: WallpaperManifest? = nil) -> WallpaperCatalog {
        WallpaperCatalog(manifest: manifest ?? mockManifest, date: WallpaperFixtures.date(day, timeZone: utc), timeZone: utc)
    }

    func test_init_showsOnlyAvailableNonEmptyItems() {
        let catalog = catalog(on: "2026-12-08")

        XCTAssertEqual(catalog.items.map(\.id), ["ecosia-projects", "abstract-nature", "winter-2026", "top-level-image"])
    }

    func test_init_hidesImagesOutsideTheirOwnDates() {
        XCTAssertNotNil(catalog(on: "2026-12-08").image(withID: "first-snow"))
        XCTAssertNil(catalog(on: "2027-01-01").image(withID: "first-snow"))
    }

    func test_init_anItemShowsOnlyWhenEveryFolderAboveItIsAvailable() {
        // `new-year` starts on 1 January inside `winter-2026`, which ends on 28 February.
        XCTAssertNil(catalog(on: "2026-12-31").image(withID: "new-year"))
        XCTAssertNotNil(catalog(on: "2027-01-01").image(withID: "new-year"))
        XCTAssertNil(catalog(on: "2027-03-01").image(withID: "new-year"))
    }

    func test_init_seasonalFoldersFollowTheirDates() {
        XCTAssertTrue(catalog(on: "2026-08-31").items.contains { $0.id == "summer-2026" })
        XCTAssertFalse(catalog(on: "2026-09-01").items.contains { $0.id == "summer-2026" })
        XCTAssertFalse(catalog(on: "2027-02-28").items.contains { $0.id == "spring-2027" })
        XCTAssertTrue(catalog(on: "2027-03-01").items.contains { $0.id == "spring-2027" })
    }

    func test_init_hidesFolderWhoseItemsAreAllUnavailable() throws {
        let json = """
        {"items": [{"type": "folder", "id": "seasonal", "title": "seasonal", "items": [
          {"type": "image", "id": "old", "title": "old", "available": {"until": "2026-01-01"},
           "thumbnail": "t.webp", "phone": {"portrait": "p.webp"}}]}]}
        """
        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8))

        XCTAssertTrue(catalog(on: "2026-12-08", manifest: manifest).items.isEmpty)
    }

    func test_init_emptyManifestHidesEverything() {
        XCTAssertEqual(catalog(on: "2026-12-08", manifest: WallpaperManifest(items: [])), .empty)
    }

    func test_images_listsEveryVisibleImageInOrder() {
        XCTAssertEqual(catalog(on: "2026-12-08").images.map(\.id),
                       ["kenya", "ethiopia", "spain", "north-america-photo", "forest", "first-snow", "snowy-forest", "top-level-image"])
    }

    func test_containsImageID_findsImagesInNestedFolders() {
        let projects = catalog(on: "2026-12-08").items[0]

        XCTAssertTrue(projects.contains(imageID: "kenya"))
        XCTAssertFalse(projects.contains(imageID: "forest"))
    }
}
