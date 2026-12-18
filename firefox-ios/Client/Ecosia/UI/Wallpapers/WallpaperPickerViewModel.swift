// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Combine
import Common
import Ecosia
import Foundation
import Redux
import UIKit

@MainActor
final class WallpaperPickerViewModel: ObservableObject {
    struct Entry: Identifiable, Equatable {
        enum Kind: Equatable {
            case folder(WallpaperManifestFolder)
            case image(WallpaperManifestImage)
            case solid
        }

        enum Thumbnail: Equatable {
            case bundled(assetName: String)
            /// Saved on the device once downloaded, so the picker works offline.
            case downloaded(WallpaperThumbnail?)
            case solid
        }

        let id: String
        let kind: Kind
        let title: String
        let thumbnail: Thumbnail
        /// Shown as a badge on folders inside a collection.
        let photoCount: Int?
    }

    /// Shown before the first manifest has loaded; a bundled wallpaper's manifest title is its ID.
    static var OfflineImage: WallpaperManifestImage {
        let forest = Wallpaper.ecosiaForest
        return WallpaperManifestImage(id: forest.id, title: forest.id, thumbnail: "", phone: WallpaperImageFiles(portrait: ""))
    }

    @Published private(set) var rootEntries: [Entry] = []
    @Published private(set) var currentWallpaperID: String
    @Published private(set) var downloadingImageID: String?
    @Published private(set) var failedImageID: String?

    let windowUUID: WindowUUID
    private let analyticsLabel: Analytics.Label.WallpaperPicker
    private let manager: EcosiaWallpaperManager
    private let dispatchStore: DispatchStore
    private var cancellables: Set<AnyCancellable> = []

    init(windowUUID: WindowUUID,
         analyticsLabel: Analytics.Label.WallpaperPicker,
         manager: EcosiaWallpaperManager = .shared,
         dispatchStore: DispatchStore = store) {
        self.windowUUID = windowUUID
        self.analyticsLabel = analyticsLabel
        self.manager = manager
        self.dispatchStore = dispatchStore
        currentWallpaperID = manager.currentWallpaperID
        manager.$currentWallpaperID
            .sink { [weak self] in self?.currentWallpaperID = $0 }
            .store(in: &cancellables)
        manager.$catalog
            .sink { [weak self] catalog in
                guard let self else { return }
                rootEntries = makeRootEntries(for: catalog)
            }
            .store(in: &cancellables)
    }

    /// Read from the current catalog, so an open folder follows a newer manifest; empty once the folder is gone.
    func entries(inFolderWithID id: String) -> [Entry] {
        guard let folder = Self.folder(withID: id, in: manager.catalog.items) else { return [] }
        return folder.items.map { entry(for: $0, showsPhotoCount: true) }
    }

    private static func folder(withID id: String, in items: [WallpaperManifestItem]) -> WallpaperManifestFolder? {
        for case .folder(let folder) in items {
            if folder.id == id { return folder }
            if let nested = Self.folder(withID: id, in: folder.items) { return nested }
        }
        return nil
    }

    func isSelected(_ entry: Entry) -> Bool {
        switch entry.kind {
        case .folder(let folder):
            return WallpaperManifestItem.folder(folder).contains(imageID: currentWallpaperID)
        case .image(let image):
            return image.id == currentWallpaperID
        case .solid:
            return currentWallpaperID == EcosiaSolidWallpaper.ID
        }
    }

    // MARK: - Building entries

    private func makeRootEntries(for catalog: WallpaperCatalog) -> [Entry] {
        let items = catalog.items.isEmpty ? [.image(Self.OfflineImage)] : catalog.items
        return items.map { entry(for: $0, showsPhotoCount: false) } + [solidEntry]
    }

    private func entry(for item: WallpaperManifestItem, showsPhotoCount: Bool) -> Entry {
        switch item {
        case .image(let image):
            return imageEntry(image, title: image.title)
        case .folder(let folder):
            if folder.items.count == 1, case .image(let onlyImage) = folder.items[0] {
                // A folder holding a single photo is selected directly, under the folder's title.
                return imageEntry(onlyImage, title: folder.title)
            }
            let images = WallpaperManifestItem.folder(folder).images
            return Entry(id: "folder-\(folder.id)",
                         kind: .folder(folder),
                         title: Self.localizedTitle(folder.title),
                         thumbnail: images.first.map { thumbnail(for: $0) } ?? .downloaded(nil),
                         photoCount: showsPhotoCount ? images.count : nil)
        }
    }

    private func imageEntry(_ image: WallpaperManifestImage, title: String) -> Entry {
        Entry(id: "image-\(image.id)",
              kind: .image(image),
              title: Self.localizedTitle(title),
              thumbnail: thumbnail(for: image),
              photoCount: nil)
    }

    private var solidEntry: Entry {
        Entry(id: "solid", kind: .solid, title: .localized(.wallpaperSolid), thumbnail: .solid, photoCount: nil)
    }

    private func thumbnail(for image: WallpaperManifestImage) -> Entry.Thumbnail {
        if let assetName = Wallpaper.ecosiaBundled(withID: image.id)?.bundledAssetName {
            return .bundled(assetName: assetName)
        }
        return .downloaded(WallpaperThumbnail(image))
    }

    func thumbnailImage(_ thumbnail: WallpaperThumbnail) async -> UIImage? {
        await manager.thumbnailImage(thumbnail)
    }

    /// A manifest title without a bundled translation shows as its raw key.
    static func localizedTitle(_ key: String) -> String {
        String.Key(rawValue: key).map { String.localized($0) } ?? key
    }

    // MARK: - Selecting

    func select(_ entry: Entry) {
        switch entry.kind {
        case .folder:
            return
        case .image(let image):
            select(image)
        case .solid:
            selectSolid()
        }
    }

    private func select(_ image: WallpaperManifestImage) {
        let changesWallpaper = image.id != currentWallpaperID
        downloadingImageID = image.id
        failedImageID = nil
        Task {
            do {
                try await manager.select(image)
                refreshHomepage()
                if changesWallpaper {
                    Analytics.shared.ntpWallpaperChanged(to: image.id, via: analyticsLabel)
                }
            } catch is CancellationError {
                // A later selection replaced this one and owns the spinner, even when it picked the same photo.
                return
            } catch {
                EcosiaLogger.error("Wallpaper selection failed: \(error.localizedDescription)")
                failedImageID = image.id
            }
            if downloadingImageID == image.id {
                downloadingImageID = nil
            }
        }
    }

    private func selectSolid() {
        let changesWallpaper = currentWallpaperID != EcosiaSolidWallpaper.ID
        downloadingImageID = nil
        failedImageID = nil
        do {
            try manager.selectSolid()
            refreshHomepage()
            if changesWallpaper {
                Analytics.shared.ntpWallpaperChanged(to: EcosiaSolidWallpaper.ID, via: analyticsLabel)
            }
        } catch {
            EcosiaLogger.error("Solid wallpaper selection failed: \(error.localizedDescription)")
        }
    }

    private func refreshHomepage() {
        // The wallpaper is shared by every window, so every homepage updates. The middleware loads the configuration itself.
        let action = WallpaperAction(
            wallpaperConfiguration: WallpaperConfiguration(),
            windowUUID: .unavailable,
            actionType: WallpaperActionType.wallpaperSelected
        )
        dispatchStore.dispatch(action)
    }
}
