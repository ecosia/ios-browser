// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// The manifest items the picker shows on a given day.
public struct WallpaperCatalog: Equatable, Sendable {
    public let items: [WallpaperManifestItem]

    public static let empty = WallpaperCatalog(items: [])

    public init(items: [WallpaperManifestItem]) {
        self.items = items
    }

    /// Drops unavailable items, with everything inside them, and folders left empty.
    public init(manifest: WallpaperManifest, date: Date, timeZone: TimeZone = .current) {
        items = Self.availableItems(manifest.items, date: date, timeZone: timeZone)
    }

    public var images: [WallpaperManifestImage] {
        items.images
    }

    public func image(withID id: String) -> WallpaperManifestImage? {
        images.first { $0.id == id }
    }

    private static func availableItems(_ items: [WallpaperManifestItem], date: Date, timeZone: TimeZone) -> [WallpaperManifestItem] {
        items.compactMap { item in
            if let available = item.available {
                guard available.includes(date, timeZone: timeZone) else { return nil }
            }
            guard case .folder(let folder) = item else { return item }

            let children = availableItems(folder.items, date: date, timeZone: timeZone)
            guard !children.isEmpty else { return nil }
            return .folder(folder.replacingItems(children))
        }
    }
}

extension WallpaperManifestItem {
    public var images: [WallpaperManifestImage] {
        switch self {
        case .image(let image): return [image]
        case .folder(let folder): return folder.items.images
        }
    }

    public func contains(imageID: String) -> Bool {
        images.contains { $0.id == imageID }
    }
}

extension Array where Element == WallpaperManifestItem {
    /// Every image, depth first, in manifest order.
    public var images: [WallpaperManifestImage] {
        flatMap(\.images)
    }
}
