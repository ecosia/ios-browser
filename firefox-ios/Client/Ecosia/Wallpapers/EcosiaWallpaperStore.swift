// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Shared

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

/// The parts of Firefox's wallpaper display layer that Ecosia's wallpaper manager writes to.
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
    func removeImages(exceptOfWallpaperIDs wallpaperIDs: Set<String>)
}

/// Firefox's wallpaper storage always uses the standard user defaults and file manager.
struct FirefoxWallpaperStore: EcosiaWallpaperStore {
    enum StoreError: Error {
        case noImagePath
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

    /// Each wallpaper's images are in a folder named after its ID, next to Firefox's thumbnails and metadata folders.
    func removeImages(exceptOfWallpaperIDs wallpaperIDs: Set<String>) {
        guard let directory = filePaths.wallpaperDirectoryPath() else { return }

        let keptFolders = wallpaperIDs.union([filePaths.thumbnailsKey, filePaths.metadataKey])
        let folders = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for folder in folders where !keptFolders.contains(folder.lastPathComponent) {
            try? FileManager.default.removeItem(at: folder)
        }
    }
}
