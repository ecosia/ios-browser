// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

final class EcosiaBundledWallpaperTests: XCTestCase {

    func test_forest_loadsItsImagesFromTheEcosiaBundle() {
        let forest = Wallpaper.ecosiaForest

        XCTAssertNotNil(forest.thumbnail)
        XCTAssertNotNil(forest.portrait)
        XCTAssertNotNil(forest.landscape)
    }

    func test_forest_needsNoResources() {
        XCTAssertFalse(Wallpaper.ecosiaForest.needsToFetchResources)
    }

    func test_bundledLookup_findsForestByItsManifestID() {
        XCTAssertEqual(Wallpaper.ecosiaBundled(withID: "forest"), .ecosiaForest)
    }

    func test_bundledLookup_returnsNilForADownloadedWallpaper() {
        XCTAssertNil(Wallpaper.ecosiaBundled(withID: "kenya"))
    }
}
