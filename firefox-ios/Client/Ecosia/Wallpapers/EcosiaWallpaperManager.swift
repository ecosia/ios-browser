// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import Ecosia

/// Fills Firefox's wallpaper display layer from Ecosia's wallpaper manifest (rules in ecosia/core `wallpapers/README.md`).
@MainActor
final class EcosiaWallpaperManager: ObservableObject {
    static let shared = EcosiaWallpaperManager()

    /// The image files a downloaded current wallpaper was saved from, to spot a new image version.
    struct DownloadedFiles: Codable, Equatable {
        let wallpaperID: String
        let files: WallpaperImageFiles
    }

    enum Keys {
        static let DownloadedFiles = "ecosia.wallpapers.downloadedFiles"
        static let ShowsDebugAvailabilityFolders = "ecosia.wallpapers.debug.showsAvailabilityFolders"
    }

    @Published private(set) var catalog: WallpaperCatalog = .empty
    @Published private(set) var currentWallpaperID: String

    let device: WallpaperDevice
    private let remoteSource: WallpaperRemoteSource
    private let store: EcosiaWallpaperStore
    private let userDefaults: UserDefaults
    private let now: () -> Date
    private var isRefreshingDownloadedImages = false
    private var latestSelectionID: String?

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
        currentWallpaperID = store.currentWallpaper.id
        refreshCatalog()
    }

    var showsDebugAvailabilityFolders: Bool {
        get { userDefaults.bool(forKey: Keys.ShowsDebugAvailabilityFolders) }
        set {
            userDefaults.set(newValue, forKey: Keys.ShowsDebugAvailabilityFolders)
            refreshCatalog()
        }
    }

    func url(for path: String) -> URL? {
        remoteSource.url(for: path)
    }

    // MARK: - App lifecycle

    /// Runs on every app activation: the day may have changed, and the manifest may be over a day old.
    func applicationDidBecomeActive(installType: EcosiaInstallType = EcosiaInstallType.get()) {
        saveDefaultWallpaperIfNeeded(installType: installType)
        refreshCatalog()
        Task {
            await refreshDownloadedImages()
            await checkForUpdates()
        }
    }

    func saveDefaultWallpaperIfNeeded(installType: EcosiaInstallType) {
        guard !hasStoredEcosiaWallpaper else { return }

        let wallpaper: Wallpaper = installType == .fresh ? .ecosiaNewUserDefault : .ecosiaExistingUserDefault
        try? setCurrent(wallpaper, downloadedFiles: nil)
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
        await refreshDownloadedImages()
    }

    private func refreshCatalog() {
        guard let manifest = remoteSource.manifest else {
            catalog = .empty
            return
        }
        let shownManifest = showsDebugAvailabilityFolders ? manifest.addingDebugAvailabilityFolders(around: now()) : manifest
        catalog = WallpaperCatalog(manifest: shownManifest, date: now())
    }

    // MARK: - Selecting

    func select(_ image: WallpaperManifestImage) async throws {
        latestSelectionID = image.id
        if let bundled = Wallpaper.ecosiaBundled(withID: image.id) {
            try setCurrent(bundled, downloadedFiles: nil)
            return
        }

        let wallpaper = Wallpaper(id: image.id,
                                  textColor: nil,
                                  cardColor: nil,
                                  logoTextColor: image.logoTextColor.map(UIColor.init(rgb:)))
        let files = image.files(for: device)
        let images = try await remoteSource.fetchImages(files)
        // The user may have picked another wallpaper while this one downloaded.
        guard latestSelectionID == image.id else { throw CancellationError() }
        try write(images, for: wallpaper)
        try setCurrent(wallpaper, downloadedFiles: files)
    }

    func selectSolid() throws {
        latestSelectionID = EcosiaSolidWallpaper.ID
        try setCurrent(EcosiaSolidWallpaper.wallpaper, downloadedFiles: nil)
    }

    private func setCurrent(_ wallpaper: Wallpaper, downloadedFiles files: WallpaperImageFiles?) throws {
        try store.setCurrentWallpaper(wallpaper)
        saveDownloadedFiles(files, for: wallpaper)
        currentWallpaperID = wallpaper.id
        store.removeImagesOfOtherWallpapers()
    }

    // MARK: - Downloaded images

    /// Downloads a new image version of the current wallpaper, which shows from the next NTP, or falls back to the default when its images are gone.
    func refreshDownloadedImages() async {
        guard !isRefreshingDownloadedImages else { return }
        isRefreshingDownloadedImages = true
        defer { isRefreshingDownloadedImages = false }

        let current = store.currentWallpaper
        // Bundled and solid wallpapers have nothing to download.
        guard let downloaded = downloadedFiles, downloaded.wallpaperID == current.id else { return }

        let hasImages = hasImages(of: current, savedFrom: downloaded.files)
        guard let image = catalog.image(withID: current.id) else {
            // A removed or expired wallpaper keeps showing until its images are gone.
            if !hasImages {
                try? setCurrent(.ecosiaExistingUserDefault, downloadedFiles: nil)
            }
            return
        }

        let files = image.files(for: device)
        let isUpToDate = hasImages && downloaded.files == files
        guard !isUpToDate else { return }

        do {
            let images = try await remoteSource.fetchImages(files)
            // The user may have picked another wallpaper during the download.
            guard store.currentWallpaper.id == current.id else { return }
            try write(images, for: current)
            saveDownloadedFiles(files, for: current)
        } catch {
            EcosiaLogger.error("Wallpaper image update failed; keeping the last good images: \(error.localizedDescription)")
        }
    }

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

    private func saveDownloadedFiles(_ files: WallpaperImageFiles?, for wallpaper: Wallpaper) {
        guard let files else {
            userDefaults.removeObject(forKey: Keys.DownloadedFiles)
            return
        }
        let record = DownloadedFiles(wallpaperID: wallpaper.id, files: files)
        userDefaults.set(try? JSONEncoder().encode(record), forKey: Keys.DownloadedFiles)
    }

    private func write(_ images: WallpaperRemoteSource.Images, for wallpaper: Wallpaper) throws {
        try store.writeImage(images.portrait, named: wallpaper.portraitID)
        if let landscape = images.landscape {
            try store.writeImage(landscape, named: wallpaper.landscapeID)
        }
    }
}
