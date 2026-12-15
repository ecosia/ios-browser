// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Shared

/// The parts of Firefox's wallpaper display layer that Ecosia's wallpaper manager writes to.
protocol EcosiaWallpaperStore {
    var currentWallpaper: Wallpaper { get }
    var hasStoredWallpaper: Bool { get }
    /// Saves the wallpaper and tells on-screen observers (status bar, impact glass) it changed.
    func setCurrentWallpaper(_ wallpaper: Wallpaper) throws
    func writeImage(_ data: Data, named name: String) throws
    func hasImage(named name: String) -> Bool
    func removeImage(named name: String) throws
    func removeImagesOfOtherWallpapers()
}

/// Firefox's wallpaper storage always uses the standard user defaults and file manager.
struct FirefoxWallpaperStore: EcosiaWallpaperStore {
    private var filePaths: WallpaperFilePathProvider {
        WallpaperFilePathProvider(with: FileManager.default)
    }

    var currentWallpaper: Wallpaper {
        WallpaperManager().currentWallpaper
    }

    var hasStoredWallpaper: Bool {
        UserDefaults.standard.object(forKey: PrefsKeys.Wallpapers.CurrentWallpaper) != nil
    }

    func setCurrentWallpaper(_ wallpaper: Wallpaper) throws {
        var result: Result<Void, Error> = .success(())
        WallpaperManager().setCurrentWallpaper(to: wallpaper) { result = $0 }
        try result.get()
    }

    /// Writes the downloaded bytes as they are; Firefox's own `store(_:withName:andKey:)` would re-encode them as PNG.
    func writeImage(_ data: Data, named name: String) throws {
        guard let path = filePaths.imagePathWith(name: name) else {
            throw CocoaError(.fileNoSuchFile)
        }
        try data.write(to: path, options: .atomic)
    }

    func hasImage(named name: String) -> Bool {
        guard let path = filePaths.imagePathWith(name: name) else { return false }
        return FileManager.default.fileExists(atPath: path.path)
    }

    func removeImage(named name: String) throws {
        guard let path = filePaths.imagePathWith(name: name) else { return }
        guard FileManager.default.fileExists(atPath: path.path) else { return }
        try FileManager.default.removeItem(at: path)
    }

    func removeImagesOfOtherWallpapers() {
        WallpaperManager().removeUnusedAssets()
    }
}
