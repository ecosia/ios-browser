// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
@testable import Client

final class MockEcosiaWallpaperStore: EcosiaWallpaperStore {
    var currentWallpaper: Wallpaper = .baseWallpaper
    var hasStoredWallpaper = false
    var images: [String: Data] = [:]
    private(set) var setCurrentWallpaperCallCount = 0

    func setCurrentWallpaper(_ wallpaper: Wallpaper) throws {
        currentWallpaper = wallpaper
        hasStoredWallpaper = true
        setCurrentWallpaperCallCount += 1
    }

    func writeImage(_ data: Data, named name: String) throws {
        images[name] = data
    }

    func hasImage(named name: String) -> Bool {
        images[name] != nil
    }

    func removeImage(named name: String) throws {
        images[name] = nil
    }

    func removeImagesOfOtherWallpapers() {
        let currentID = currentWallpaper.id
        images = images.filter { $0.key.hasPrefix(currentID + "_") }
    }
}
