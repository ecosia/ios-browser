// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import Ecosia

/// Fills Firefox's wallpaper display layer from Ecosia's wallpaper manifest (rules in ecosia/core `wallpapers/README.md`).
@MainActor
final class EcosiaWallpaperManager {
    static let shared = EcosiaWallpaperManager()

    /// The image files a downloaded current wallpaper was saved from, to spot a new image version.
    struct DownloadedFiles: Codable, Equatable {
        let wallpaperID: String
        let files: WallpaperImageFiles
    }

    enum Keys {
        static let DownloadedFiles = "ecosia.wallpapers.downloadedFiles"
    }

    private(set) var catalog: WallpaperCatalog = .empty

    let device: WallpaperDevice
    private let remoteSource: WallpaperRemoteSource
    private let store: EcosiaWallpaperStore
    private let userDefaults: UserDefaults
    private let now: () -> Date
    /// Counts the user's picks, so a download can tell that a later pick, even of the same wallpaper, replaced it.
    private var selectionCount = 0

    init(remoteSource: WallpaperRemoteSource = WallpaperRemoteSource(),
         store: EcosiaWallpaperStore = FirefoxWallpaperStore(),
         userDefaults: UserDefaults = .standard,
         device: WallpaperDevice = UIDevice.current.userInterfaceIdiom == .pad ? .tablet : .phone,
         now: @escaping () -> Date = Date.init) {
        self.remoteSource = remoteSource
        self.store = store
        self.userDefaults = userDefaults
        self.device = device
        self.now = now
        refreshCatalog()
    }

    // MARK: - App lifecycle

    /// Runs on every app activation: the day may have changed, and the manifest may be over a day old.
    func applicationDidBecomeActive() {
        saveDefaultWallpaperIfNeeded()
        refreshCatalog()
        Task { await checkForUpdates() }
    }

    func saveDefaultWallpaperIfNeeded() {
        guard !hasStoredEcosiaWallpaper else { return }

        do {
            try setCurrent(.ecosiaForest, downloadedFiles: nil)
        } catch {
            EcosiaLogger.error("Saving the default wallpaper failed: \(error.localizedDescription)")
        }
    }

    /// A stored Firefox wallpaper from before Ecosia disabled Firefox's wallpapers doesn't count.
    private var hasStoredEcosiaWallpaper: Bool {
        guard store.hasStoredWallpaper else { return false }

        let storedID = store.currentWallpaper.id
        let isBundled = Wallpaper.ecosiaBundled(withID: storedID) != nil
        let isSolid = storedID == EcosiaSolidWallpaper.ID
        let isDownloaded = downloadedFiles?.wallpaperID == storedID
        return isBundled || isSolid || isDownloaded
    }

    // MARK: - Manifest

    func checkForUpdates() async {
        guard await remoteSource.updateManifestIfOutdated() else { return }
        refreshCatalog()
    }

    private func refreshCatalog() {
        guard let manifest = remoteSource.manifest else {
            catalog = .empty
            return
        }
        catalog = WallpaperCatalog(manifest: manifest, date: now())
    }

    // MARK: - Selecting

    func select(_ image: WallpaperManifestImage) async throws {
        selectionCount += 1
        let selection = selectionCount
        if let bundled = Wallpaper.ecosiaBundled(withID: image.id) {
            try setCurrent(bundled, downloadedFiles: nil)
            return
        }

        let wallpaper = Wallpaper(id: image.id, textColor: nil, cardColor: nil, logoTextColor: nil)
        let files = image.files(for: device)
        let images = try await remoteSource.fetchImages(files)
        // The user may have picked another wallpaper, or this one again, while this one downloaded.
        guard selection == selectionCount else { throw CancellationError() }
        try write(images, for: wallpaper)
        try setCurrent(wallpaper, downloadedFiles: files)
    }

    func selectSolid() throws {
        selectionCount += 1
        try setCurrent(EcosiaSolidWallpaper.wallpaper, downloadedFiles: nil)
    }

    private func setCurrent(_ wallpaper: Wallpaper, downloadedFiles files: WallpaperImageFiles?) throws {
        try store.setCurrentWallpaper(wallpaper)
        saveDownloadedFiles(files, for: wallpaper)
        store.removeImagesOfOtherWallpapers()
    }

    // MARK: - Downloaded images

    var downloadedFiles: DownloadedFiles? {
        guard let data = userDefaults.data(forKey: Keys.DownloadedFiles) else { return nil }
        return try? JSONDecoder().decode(DownloadedFiles.self, from: data)
    }

    private func saveDownloadedFiles(_ files: WallpaperImageFiles?, for wallpaper: Wallpaper) {
        guard let files else {
            userDefaults.removeObject(forKey: Keys.DownloadedFiles)
            return
        }
        let record = DownloadedFiles(wallpaperID: wallpaper.id, files: files)
        userDefaults.set(try? JSONEncoder().encode(record), forKey: Keys.DownloadedFiles)
    }

    private func write(_ images: WallpaperImages, for wallpaper: Wallpaper) throws {
        try store.writeImage(images.portrait, named: wallpaper.portraitID)
        // A version without a landscape image must not leave the previous one showing on tablets.
        guard let landscape = images.landscape else {
            try store.removeImage(named: wallpaper.landscapeID)
            return
        }
        try store.writeImage(landscape, named: wallpaper.landscapeID)
    }
}
