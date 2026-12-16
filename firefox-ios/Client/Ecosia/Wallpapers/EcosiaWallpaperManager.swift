// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Combine
import Ecosia
import UIKit

/// Fills Firefox's wallpaper display layer from Ecosia's wallpaper manifest (rules in ecosia/core `wallpapers/README.md`).
@MainActor
final class EcosiaWallpaperManager: ObservableObject {
    static let shared = EcosiaWallpaperManager()

    /// The image files a downloaded current wallpaper was saved from, to spot a new image version.
    struct DownloadedFiles: Codable, Equatable {
        let wallpaperID: String
        let files: WallpaperImageFiles
    }

    private enum Keys {
        static let DownloadedWallpapers = "ecosia.wallpapers.downloadedWallpapers"
    }

    @Published private(set) var catalog: WallpaperCatalog = .empty
    @Published private(set) var currentWallpaperID: String

    let device: WallpaperDevice
    private let remoteSource: WallpaperRemoteSource
    private let store: EcosiaWallpaperStore
    private let userDefaults: UserDefaults
    private let now: () -> Date
    private let prefetchImages: ([URL]) async -> Void
    private var downloadedImagesRefresh: Task<Void, Never>?
    private var isPrefetchingThumbnails = false
    /// Counts the user's picks, so a download can tell that a later pick, even of the same wallpaper, replaced it.
    private var selectionCount = 0

    init(remoteSource: WallpaperRemoteSource = WallpaperRemoteSource(),
         store: EcosiaWallpaperStore = FirefoxWallpaperStore(),
         userDefaults: UserDefaults = .standard,
         device: WallpaperDevice = UIDevice.current.userInterfaceIdiom == .pad ? .tablet : .phone,
         now: @escaping () -> Date = Date.init,
         prefetchImages: @escaping ([URL]) async -> Void = { await ImageCacheLoader.prefetch($0) }) {
        self.remoteSource = remoteSource
        self.store = store
        self.userDefaults = userDefaults
        self.device = device
        self.now = now
        self.prefetchImages = prefetchImages
        currentWallpaperID = store.currentWallpaper.id
        refreshCatalog()
    }

    // MARK: - App lifecycle

    /// Runs on every app activation: the day may have changed, and the manifest may be over a day old.
    func applicationDidBecomeActive() {
        saveDefaultWallpaperIfNeeded()
        refreshCatalog()
        Task {
            await refreshDownloadedImages()
            await checkForUpdates()
            await prefetchThumbnails()
        }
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
        let isDownloaded = downloadedWallpapers.contains { $0.wallpaperID == storedID }
        return isBundled || isSolid || isDownloaded
    }

    // MARK: - Manifest

    func checkForUpdates() async {
        guard await remoteSource.updateManifestIfOutdated() else { return }
        refreshCatalog()
        await refreshDownloadedImages()
    }

    private func refreshCatalog() {
        // Without a manifest nothing says which wallpapers are gone, so downloads stay.
        guard let manifest = remoteSource.manifest else {
            catalog = .empty
            return
        }
        catalog = WallpaperCatalog(manifest: manifest, date: now())
        removeDownloadsThePickerNoLongerLists()
    }

    func thumbnailURL(for image: WallpaperManifestImage) -> URL? {
        remoteSource.imageURL(for: image.thumbnail)
    }

    /// Caches the picker's thumbnails so it shows them offline. Runs on every activation, so an interrupted run carries on
    /// where it stopped; the picker downloads any thumbnail still missing when it shows it.
    func prefetchThumbnails() async {
        // The run in progress already covers the catalog.
        guard !isPrefetchingThumbnails else { return }

        isPrefetchingThumbnails = true
        defer { isPrefetchingThumbnails = false }

        // Bundled wallpapers show their bundled image instead.
        let remoteImages = catalog.images.filter { Wallpaper.ecosiaBundled(withID: $0.id) == nil }
        await prefetchImages(remoteImages.compactMap(thumbnailURL(for:)))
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
        guard !hasDownloaded(wallpaper, savedFrom: files) else {
            // The wallpaper on screen needs nothing.
            guard store.currentWallpaper.id != wallpaper.id else { return }
            try setCurrent(wallpaper, downloadedFiles: DownloadedFiles(wallpaperID: wallpaper.id, files: files))
            return
        }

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

    /// A wallpaper picked before needs no download while its images are up to date and on the device.
    private func hasDownloaded(_ wallpaper: Wallpaper, savedFrom files: WallpaperImageFiles) -> Bool {
        // A newer manifest may list new image files.
        guard downloadedWallpapers.contains(DownloadedFiles(wallpaperID: wallpaper.id, files: files)) else { return false }
        return hasImages(of: wallpaper, savedFrom: files)
    }

    private func setCurrent(_ wallpaper: Wallpaper, downloadedFiles: DownloadedFiles?) throws {
        try store.setCurrentWallpaper(wallpaper)
        currentWallpaperID = wallpaper.id
        if let downloadedFiles {
            rememberDownload(downloadedFiles)
        }
        let keptWallpaperIDs = Set(downloadedWallpapers.map(\.wallpaperID)).union([wallpaper.id])
        store.removeImages(exceptOfWallpaperIDs: keptWallpaperIDs)
    }

    // MARK: - Downloaded images

    /// Downloads a new image version of the current wallpaper, which shows from the next NTP, or falls back to the default when its images are gone.
    func refreshDownloadedImages() async {
        // Refreshes run one after another, each with the catalog as it is when it starts.
        let previousRefresh = downloadedImagesRefresh
        let refresh = Task {
            await previousRefresh?.value
            await refreshCurrentWallpaperImages()
        }
        downloadedImagesRefresh = refresh
        await refresh.value
    }

    private func refreshCurrentWallpaperImages() async {
        let current = store.currentWallpaper
        // Bundled and solid wallpapers have nothing to download.
        guard downloadedFiles?.wallpaperID == current.id else { return }

        guard let image = catalog.image(withID: current.id) else {
            fallBackToDefaultIfNTPCannotShow(current)
            return
        }

        let files = image.files(for: device)
        guard !hasDownloaded(current, savedFrom: files) else { return }

        let selection = selectionCount
        do {
            let images = try await remoteSource.fetchImages(files)
            let staged = try await store.stageImages(imageUpdates(images, for: current))
            // The user may have picked another wallpaper, or this one again with newer images, while this one downloaded.
            guard selection == selectionCount else {
                store.discardImages(staged)
                return
            }
            try store.replaceImages(with: staged)
            rememberDownload(DownloadedFiles(wallpaperID: current.id, files: files))
        } catch {
            EcosiaLogger.error("Wallpaper image update failed; keeping the last good images: \(error.localizedDescription)")
        }
    }

    /// A removed or expired wallpaper keeps showing as long as the NTP can show it, which needs only the portrait image.
    private func fallBackToDefaultIfNTPCannotShow(_ wallpaper: Wallpaper) {
        guard !store.hasImage(named: wallpaper.portraitID) else { return }

        do {
            try setCurrent(.ecosiaForest, downloadedFiles: nil)
        } catch {
            EcosiaLogger.error("Falling back to the default wallpaper failed: \(error.localizedDescription)")
        }
    }

    private func hasImages(of wallpaper: Wallpaper, savedFrom files: WallpaperImageFiles) -> Bool {
        guard store.hasImage(named: wallpaper.portraitID) else { return false }
        // Without a landscape file the portrait image is shown in landscape too.
        guard files.landscape != nil else { return true }
        return store.hasImage(named: wallpaper.landscapeID)
    }

    /// The image files of the wallpaper on screen, when it was downloaded.
    var downloadedFiles: DownloadedFiles? {
        let currentID = store.currentWallpaper.id
        return downloadedWallpapers.first { $0.wallpaperID == currentID }
    }

    /// The downloaded wallpapers whose images are kept, most recently picked first.
    var downloadedWallpapers: [DownloadedFiles] {
        guard let data = userDefaults.data(forKey: Keys.DownloadedWallpapers) else { return [] }
        return (try? JSONDecoder().decode([DownloadedFiles].self, from: data)) ?? []
    }

    private func rememberDownload(_ downloadedFiles: DownloadedFiles) {
        let others = downloadedWallpapers.filter { $0.wallpaperID != downloadedFiles.wallpaperID }
        saveDownloadedWallpapers([downloadedFiles] + others)
    }

    /// Every downloaded wallpaper keeps its images, so picking it again needs no download and works offline,
    /// until the picker no longer lists it. The wallpaper on screen keeps its images either way.
    private func removeDownloadsThePickerNoLongerLists() {
        let currentID = store.currentWallpaper.id
        let listed = downloadedWallpapers.filter { $0.wallpaperID == currentID || catalog.image(withID: $0.wallpaperID) != nil }
        // Every downloaded wallpaper is still listed.
        guard listed.count < downloadedWallpapers.count else { return }

        saveDownloadedWallpapers(listed)
        store.removeImages(exceptOfWallpaperIDs: Set(listed.map(\.wallpaperID)).union([currentID]))
    }

    private func saveDownloadedWallpapers(_ downloadedWallpapers: [DownloadedFiles]) {
        userDefaults.set(try? JSONEncoder().encode(downloadedWallpapers), forKey: Keys.DownloadedWallpapers)
    }

    /// A version without a landscape image removes the previous one, so tablets don't keep showing it.
    private func imageUpdates(_ images: WallpaperImages, for wallpaper: Wallpaper) -> [WallpaperImageUpdate] {
        [WallpaperImageUpdate(name: wallpaper.portraitID, data: images.portrait),
         WallpaperImageUpdate(name: wallpaper.landscapeID, data: images.landscape)]
    }
}
