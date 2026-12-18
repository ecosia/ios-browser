// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

@MainActor
final class EcosiaSolidWallpaperTests: XCTestCase {

    func test_ID_isNotFirefoxsDefault() {
        XCTAssertNotEqual(EcosiaSolidWallpaper.wallpaper.id, Wallpaper.baseWallpaper.id)
    }

    func test_wallpaper_hasNoImage() {
        XCTAssertFalse(EcosiaSolidWallpaper.wallpaper.hasImage)
    }

    func test_wallpaper_needsNoResources() {
        XCTAssertFalse(EcosiaSolidWallpaper.wallpaper.needsToFetchResources)
    }
}
