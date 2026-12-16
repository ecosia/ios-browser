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

    private enum Keys {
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

    /// Throws `CancellationError` when a later pick replaced this one, which callers shouldn't show as a failure.
    func select(_ image: WallpaperManifestImage) async throws {
        selectionCount += 1
        let selection = selectionCount
        if let bundled = Wallpaper.ecosiaBundled(withID: image.id) {
            try setCurrent(bundled, downloadedFiles: nil)
            return
        }

        let wallpaper = Wallpaper(id: image.id, textColor: nil, cardColor: nil, logoTextColor: nil)
        let files = image.files(for: device)
        guard !isShowing(wallpaper, savedFrom: files) else { return }

        let staged: [StagedWallpaperImage]
        do {
            let images = try await remoteSource.fetchImages(files)
            staged = try await store.stageImages(imageUpdates(images, for: wallpaper))
        } catch {
            // A pick the user already replaced doesn't report its failure.
            guard selection == selectionCount else { throw CancellationError() }
            throw error
        }
        // The user may have picked another wallpaper, or this one again, while this one downloaded.
        guard selection == selectionCount else {
            store.discardImages(staged)
            throw CancellationError()
        }
        try store.replaceImages(with: staged)
        try setCurrent(wallpaper, downloadedFiles: DownloadedFiles(wallpaperID: wallpaper.id, files: files))
    }

    func selectSolid() throws {
        selectionCount += 1
        try setCurrent(EcosiaSolidWallpaper.wallpaper, downloadedFiles: nil)
    }

    /// Picking the wallpaper on screen again needs no download while its images are up to date and on the device.
    private func isShowing(_ wallpaper: Wallpaper, savedFrom files: WallpaperImageFiles) -> Bool {
        guard store.currentWallpaper.id == wallpaper.id else { return false }
        // A newer manifest may list new image files.
        guard downloadedFiles == DownloadedFiles(wallpaperID: wallpaper.id, files: files) else { return false }
        return hasImages(of: wallpaper, savedFrom: files)
    }

    private func setCurrent(_ wallpaper: Wallpaper, downloadedFiles: DownloadedFiles?) throws {
        try store.setCurrentWallpaper(wallpaper)
        saveDownloadedFiles(downloadedFiles)
        store.removeImagesOfOtherWallpapers()
    }

    // MARK: - Downloaded images

    private func hasImages(of wallpaper: Wallpaper, savedFrom files: WallpaperImageFiles) -> Bool {
        guard store.hasImage(named: wallpaper.portraitID) else { return false }
        // Without a landscape file the portrait image is shown in landscape too.
        guard files.landscape != nil else { return true }
        return store.hasImage(named: wallpaper.landscapeID)
    }

    var downloadedFiles: DownloadedFiles? {
        guard let data = userDefaults.data(forKey: Keys.DownloadedFiles) else { return nil }
        return try? JSONDecoder().decode(DownloadedFiles.self, from: data)
    }

    private func saveDownloadedFiles(_ downloadedFiles: DownloadedFiles?) {
        guard let downloadedFiles else {
            userDefaults.removeObject(forKey: Keys.DownloadedFiles)
            return
        }
        userDefaults.set(try? JSONEncoder().encode(downloadedFiles), forKey: Keys.DownloadedFiles)
    }

    /// A version without a landscape image removes the previous one, so tablets don't keep showing it.
    private func imageUpdates(_ images: WallpaperImages, for wallpaper: Wallpaper) -> [WallpaperImageUpdate] {
        [WallpaperImageUpdate(name: wallpaper.portraitID, data: images.portrait),
         WallpaperImageUpdate(name: wallpaper.landscapeID, data: images.landscape)]
    }
}
