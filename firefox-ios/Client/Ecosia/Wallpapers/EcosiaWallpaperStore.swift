// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Ecosia
import Foundation
import Shared
import UIKit

/// New contents for a stored wallpaper image; `nil` data removes the image.
struct WallpaperImageUpdate: Sendable {
    let name: String
    let data: Data?
}

/// A wallpaper image update written to a temporary file; a `nil` file removes the image.
struct StagedWallpaperImage: Sendable {
    let name: String
    let fileURL: URL?
}

/// The manifest files a downloaded wallpaper's images were saved from. Firefox saves the images under fixed names,
/// so this is what tells a new image version apart.
struct DownloadedWallpaper: Codable, Equatable {
    let wallpaperID: String
    let files: WallpaperImageFiles
}

/// A picker thumbnail as the manifest lists it. A new version has a new path, so it's saved as a new file.
struct WallpaperThumbnail: Hashable, Sendable {
    let wallpaperID: String
    let path: String

    init(_ image: WallpaperManifestImage) {
        wallpaperID = image.id
        path = image.thumbnail
    }

    var fileName: String {
        "\(wallpaperID)_\((path as NSString).lastPathComponent)"
    }
}

/// Everything Ecosia saves for wallpapers apart from the manifest: the current wallpaper and full-size images,
/// in Firefox's storage where the NTP reads them, plus the download records, the picker's thumbnails and the debug setting.
@MainActor
protocol EcosiaWallpaperStore {
    var currentWallpaper: Wallpaper { get }
    var hasStoredWallpaper: Bool { get }
    /// Saves the wallpaper and tells on-screen observers (status bar, impact glass) it changed.
    func setCurrentWallpaper(_ wallpaper: Wallpaper) throws
    func hasImage(named name: String) -> Bool
    /// Writes the images to temporary files away from the main actor, so a failed write leaves the stored images alone.
    func stageImages(_ updates: [WallpaperImageUpdate]) async throws -> [StagedWallpaperImage]
    /// Moves staged images into place, which only renames files, so the stored images change together.
    func replaceImages(with staged: [StagedWallpaperImage]) throws
    func discardImages(_ staged: [StagedWallpaperImage])

    /// The downloaded wallpapers whose images are kept, most recently picked first.
    var downloadedWallpapers: [DownloadedWallpaper] { get }
    /// Records a download whose images are in place as the most recently picked.
    func rememberDownload(_ download: DownloadedWallpaper)
    /// Removes the records and images of every downloaded wallpaper except these.
    func removeDownloads(exceptOfWallpaperIDs wallpaperIDs: Set<String>)

    func hasThumbnail(_ thumbnail: WallpaperThumbnail) -> Bool
    func thumbnailImage(_ thumbnail: WallpaperThumbnail) -> UIImage?
    /// Writes away from the main actor; a thumbnail is replaced in one step, so it's never half written.
    func saveThumbnail(_ data: Data, for thumbnail: WallpaperThumbnail) async throws
    func removeThumbnails(exceptOf thumbnails: Set<WallpaperThumbnail>)

    var showsDebugAvailabilityFolders: Bool { get }
    func setShowsDebugAvailabilityFolders(_ isOn: Bool)
}

/// Firefox's wallpaper storage always uses the standard user defaults and file manager, so only Ecosia's own data
/// can be put elsewhere.
struct EcosiaWallpaperDiskStore: EcosiaWallpaperStore {
    enum StoreError: Error {
        case noImagePath
        case noThumbnailsDirectory
    }

    private enum Keys {
        static let DownloadedWallpapers = "ecosia.wallpapers.downloadedWallpapers"
        static let ShowsDebugAvailabilityFolders = "ecosia.wallpapers.showsDebugAvailabilityFolders"
    }

    static var defaultThumbnailsDirectory: URL? {
        WallpaperRemoteSource.ecosiaDirectoryURL?.appendingPathComponent("thumbnails", isDirectory: true)
    }

    private let userDefaults: UserDefaults
    private let thumbnailsDirectory: URL?

    init(userDefaults: UserDefaults = .standard, thumbnailsDirectory: URL? = Self.defaultThumbnailsDirectory) {
        self.userDefaults = userDefaults
        self.thumbnailsDirectory = thumbnailsDirectory
    }

    /// A stored image that was replaced or removed, and where its previous file is kept.
    private struct ReplacedImage {
        let path: URL
        let previousFile: URL?
    }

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
        // Firefox saves the wallpaper and calls the completion before returning, so `result` is set by the next line.
        WallpaperManager().setCurrentWallpaper(to: wallpaper) { result = $0 }
        try result.get()
    }

    func hasImage(named name: String) -> Bool {
        guard let path = filePaths.imagePathWith(name: name) else { return false }
        return FileManager.default.fileExists(atPath: path.path)
    }

    func stageImages(_ updates: [WallpaperImageUpdate]) async throws -> [StagedWallpaperImage] {
        try await Self.writeTemporaryFiles(updates)
    }

    /// Writes the downloaded bytes as they are; Firefox's own `store(_:withName:andKey:)` would re-encode them as PNG.
    /// Runs off the main actor so writing full-size images doesn't block the UI.
    nonisolated private static func writeTemporaryFiles(_ updates: [WallpaperImageUpdate]) async throws -> [StagedWallpaperImage] {
        var staged: [StagedWallpaperImage] = []
        do {
            for update in updates {
                staged.append(StagedWallpaperImage(name: update.name, fileURL: try writeTemporaryFile(update.data)))
            }
        } catch {
            removeTemporaryFiles(staged)
            throw error
        }
        return staged
    }

    nonisolated private static func writeTemporaryFile(_ data: Data?) throws -> URL? {
        guard let data else { return nil }
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("wallpaper-\(UUID().uuidString)")
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    func replaceImages(with staged: [StagedWallpaperImage]) throws {
        var replaced: [ReplacedImage] = []
        do {
            for image in staged {
                replaced.append(try replaceImage(image))
            }
        } catch {
            // Puts the previous files back, so the stored images never mix two versions.
            replaced.reversed().forEach(restore)
            Self.removeTemporaryFiles(staged)
            throw error
        }
        for previousFile in replaced.compactMap(\.previousFile) {
            try? FileManager.default.removeItem(at: previousFile)
        }
    }

    /// Keeps the stored file next to the new one until every image is in place.
    private func replaceImage(_ image: StagedWallpaperImage) throws -> ReplacedImage {
        guard let path = filePaths.imagePathWith(name: image.name) else { throw StoreError.noImagePath }

        let previousFile = path.appendingPathExtension("previous")
        // A replacement interrupted before it finished may have left one behind.
        try? FileManager.default.removeItem(at: previousFile)

        // Without a stored file there's nothing to keep.
        guard FileManager.default.fileExists(atPath: path.path) else {
            if let fileURL = image.fileURL {
                try FileManager.default.moveItem(at: fileURL, to: path)
            }
            return ReplacedImage(path: path, previousFile: nil)
        }

        if let fileURL = image.fileURL {
            _ = try FileManager.default.replaceItemAt(path,
                                                      withItemAt: fileURL,
                                                      backupItemName: previousFile.lastPathComponent,
                                                      options: .withoutDeletingBackupItem)
        } else {
            try FileManager.default.moveItem(at: path, to: previousFile)
        }
        return ReplacedImage(path: path, previousFile: previousFile)
    }

    private func restore(_ replaced: ReplacedImage) {
        try? FileManager.default.removeItem(at: replaced.path)
        guard let previousFile = replaced.previousFile else { return }
        try? FileManager.default.moveItem(at: previousFile, to: replaced.path)
    }

    func discardImages(_ staged: [StagedWallpaperImage]) {
        Self.removeTemporaryFiles(staged)
    }

    nonisolated private static func removeTemporaryFiles(_ staged: [StagedWallpaperImage]) {
        for fileURL in staged.compactMap(\.fileURL) {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }

    // MARK: - Downloads

    var downloadedWallpapers: [DownloadedWallpaper] {
        guard let data = userDefaults.data(forKey: Keys.DownloadedWallpapers) else { return [] }
        return (try? JSONDecoder().decode([DownloadedWallpaper].self, from: data)) ?? []
    }

    func rememberDownload(_ download: DownloadedWallpaper) {
        let others = downloadedWallpapers.filter { $0.wallpaperID != download.wallpaperID }
        saveDownloadedWallpapers([download] + others)
    }

    func removeDownloads(exceptOfWallpaperIDs wallpaperIDs: Set<String>) {
        let kept = downloadedWallpapers.filter { wallpaperIDs.contains($0.wallpaperID) }
        // Most activations remove nothing.
        if kept != downloadedWallpapers {
            saveDownloadedWallpapers(kept)
        }
        removeImageFolders(exceptOfWallpaperIDs: wallpaperIDs)
    }

    private func saveDownloadedWallpapers(_ downloads: [DownloadedWallpaper]) {
        userDefaults.set(try? JSONEncoder().encode(downloads), forKey: Keys.DownloadedWallpapers)
    }

    /// Each wallpaper's images are in a folder named after its ID, next to Firefox's thumbnails and metadata folders.
    /// Folders without a record go too, such as those of a download that never finished.
    private func removeImageFolders(exceptOfWallpaperIDs wallpaperIDs: Set<String>) {
        guard let directory = filePaths.wallpaperDirectoryPath() else { return }

        let keptFolders = wallpaperIDs.union([filePaths.thumbnailsKey, filePaths.metadataKey])
        for folder in Self.contents(of: directory) where !keptFolders.contains(folder.lastPathComponent) {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    // MARK: - Debug

    var showsDebugAvailabilityFolders: Bool {
        userDefaults.bool(forKey: Keys.ShowsDebugAvailabilityFolders)
    }

    func setShowsDebugAvailabilityFolders(_ isOn: Bool) {
        userDefaults.set(isOn, forKey: Keys.ShowsDebugAvailabilityFolders)
    }

    // MARK: - Thumbnails

    func hasThumbnail(_ thumbnail: WallpaperThumbnail) -> Bool {
        guard let fileURL = fileURL(for: thumbnail) else { return false }
        return FileManager.default.fileExists(atPath: fileURL.path)
    }

    func thumbnailImage(_ thumbnail: WallpaperThumbnail) -> UIImage? {
        guard let fileURL = fileURL(for: thumbnail) else { return nil }
        return UIImage(contentsOfFile: fileURL.path)
    }

    func saveThumbnail(_ data: Data, for thumbnail: WallpaperThumbnail) async throws {
        guard let thumbnailsDirectory, let fileURL = fileURL(for: thumbnail) else { throw StoreError.noThumbnailsDirectory }
        try await Self.write(data, to: fileURL, in: thumbnailsDirectory)
    }

    nonisolated private static func write(_ data: Data, to fileURL: URL, in directory: URL) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    func removeThumbnails(exceptOf thumbnails: Set<WallpaperThumbnail>) {
        guard let thumbnailsDirectory else { return }

        let keptFiles = Set(thumbnails.map(\.fileName))
        for file in Self.contents(of: thumbnailsDirectory) where !keptFiles.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func fileURL(for thumbnail: WallpaperThumbnail) -> URL? {
        thumbnailsDirectory?.appendingPathComponent(thumbnail.fileName)
    }

    private static func contents(of directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }
}
