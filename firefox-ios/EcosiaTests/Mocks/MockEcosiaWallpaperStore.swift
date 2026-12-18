// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import UIKit
@testable import Client

final class MockEcosiaWallpaperStore: EcosiaWallpaperStore {
    var currentWallpaper: Wallpaper = .baseWallpaper
    var hasStoredWallpaper = false
    var images: [String: Data] = [:]
    var stageImagesError: Error?
    private(set) var stagedImages: [URL: Data] = [:]
    private(set) var setCurrentWallpaperCallCount = 0

    func setCurrentWallpaper(_ wallpaper: Wallpaper) throws {
        currentWallpaper = wallpaper
        hasStoredWallpaper = true
        setCurrentWallpaperCallCount += 1
    }

    func stageImages(_ updates: [WallpaperImageUpdate]) async throws -> [StagedWallpaperImage] {
        if let stageImagesError { throw stageImagesError }
        return updates.map { update in
            guard let data = update.data else { return StagedWallpaperImage(name: update.name, fileURL: nil) }
            let fileURL = URL(fileURLWithPath: "/staged/\(UUID().uuidString)")
            stagedImages[fileURL] = data
            return StagedWallpaperImage(name: update.name, fileURL: fileURL)
        }
    }

    func replaceImages(with staged: [StagedWallpaperImage]) throws {
        for image in staged {
            images[image.name] = image.fileURL.flatMap { stagedImages.removeValue(forKey: $0) }
        }
    }

    func discardImages(_ staged: [StagedWallpaperImage]) {
        for fileURL in staged.compactMap(\.fileURL) {
            stagedImages[fileURL] = nil
        }
    }

    func hasImage(named name: String) -> Bool {
        images[name] != nil
    }

    // MARK: - Downloads

    private(set) var downloadedWallpapers: [DownloadedWallpaper] = []

    func rememberDownload(_ download: DownloadedWallpaper) {
        downloadedWallpapers = [download] + downloadedWallpapers.filter { $0.wallpaperID != download.wallpaperID }
    }

    func removeDownloads(exceptOfWallpaperIDs wallpaperIDs: Set<String>) {
        downloadedWallpapers = downloadedWallpapers.filter { wallpaperIDs.contains($0.wallpaperID) }
        images = images.filter { name, _ in wallpaperIDs.contains { name.hasPrefix($0 + "_") } }
    }

    // MARK: - Debug

    private(set) var showsDebugAvailabilityFolders = false

    func setShowsDebugAvailabilityFolders(_ isOn: Bool) {
        showsDebugAvailabilityFolders = isOn
    }

    // MARK: - Thumbnails

    /// Saved thumbnails by file name.
    var thumbnails: [String: Data] = [:]
    var saveThumbnailError: Error?

    func hasThumbnail(_ thumbnail: WallpaperThumbnail) -> Bool {
        thumbnails[thumbnail.fileName] != nil
    }

    func thumbnailImage(_ thumbnail: WallpaperThumbnail) -> UIImage? {
        thumbnails[thumbnail.fileName].flatMap(UIImage.init(data:))
    }

    func saveThumbnail(_ data: Data, for thumbnail: WallpaperThumbnail) async throws {
        if let saveThumbnailError { throw saveThumbnailError }
        thumbnails[thumbnail.fileName] = data
    }

    func removeThumbnails(exceptOf kept: Set<WallpaperThumbnail>) {
        let keptFiles = Set(kept.map(\.fileName))
        thumbnails = thumbnails.filter { keptFiles.contains($0.key) }
    }
}
