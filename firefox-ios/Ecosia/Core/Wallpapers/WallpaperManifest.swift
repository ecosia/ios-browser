// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// The wallpaper manifest, as documented in ecosia/core `wallpapers/README.md`.
public struct WallpaperManifest: Decodable, Equatable, Sendable {
    /// The name of the manifest on the CDN; its version matches the format this type decodes.
    public static let FileName = "ios.v1.json"

    public let items: [WallpaperManifestItem]

    public init(items: [WallpaperManifestItem]) {
        self.items = items
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = try container.decode([FailableItem].self, forKey: .items).compactMap(\.item)
        // A repeated ID resolves to its first image, which is fine, but the manifest should be fixed.
        let imagesByID = Dictionary(grouping: items.images, by: \.id)
        let duplicateIDs = imagesByID.filter { $0.value.count > 1 }.keys.sorted()
        if !duplicateIDs.isEmpty {
            EcosiaLogger.warning("Wallpaper manifest repeats image IDs: \(duplicateIDs)")
        }
    }

    private enum CodingKeys: String, CodingKey {
        case items
    }
}

public enum WallpaperManifestItem: Equatable, Sendable {
    case folder(WallpaperManifestFolder)
    case image(WallpaperManifestImage)

    public var id: String {
        switch self {
        case .folder(let folder): return folder.id
        case .image(let image): return image.id
        }
    }

    public var available: WallpaperAvailability? {
        switch self {
        case .folder(let folder): return folder.available
        case .image(let image): return image.available
        }
    }
}

public struct WallpaperManifestFolder: Equatable, Sendable {
    public let id: String
    public let title: String
    public let available: WallpaperAvailability?
    public let items: [WallpaperManifestItem]

    public init(id: String, title: String, available: WallpaperAvailability? = nil, items: [WallpaperManifestItem]) {
        self.id = id
        self.title = title
        self.available = available
        self.items = items
    }

    public func replacingItems(_ items: [WallpaperManifestItem]) -> WallpaperManifestFolder {
        WallpaperManifestFolder(id: id, title: title, available: available, items: items)
    }
}

public struct WallpaperManifestImage: Equatable, Sendable {
    public let id: String
    public let title: String
    public let available: WallpaperAvailability?
    public let thumbnail: String
    public let phone: WallpaperImageFiles
    public let tablet: WallpaperImageFiles
    /// The manifest's `#RRGGBB` as `0xRRGGBB`.
    public let logoTextColor: Int?

    public init(id: String,
                title: String,
                available: WallpaperAvailability? = nil,
                thumbnail: String,
                phone: WallpaperImageFiles,
                tablet: WallpaperImageFiles? = nil,
                logoTextColor: Int? = nil) {
        self.id = id
        self.title = title
        self.available = available
        self.thumbnail = thumbnail
        self.phone = phone
        self.tablet = tablet ?? phone
        self.logoTextColor = logoTextColor
    }

    public func files(for device: WallpaperDevice) -> WallpaperImageFiles {
        switch device {
        case .phone: return phone
        case .tablet: return tablet
        }
    }
}

/// Image paths for one device; without a landscape image the portrait one is shown in landscape too.
public struct WallpaperImageFiles: Codable, Equatable, Sendable {
    public let portrait: String
    public let landscape: String?

    public init(portrait: String, landscape: String? = nil) {
        self.portrait = portrait
        self.landscape = landscape
    }
}

public enum WallpaperDevice: Sendable {
    case phone
    case tablet
}

// MARK: - Decoding

/// Decodes one manifest item, or `nil` for an item the app can't use.
private struct FailableItem: Decodable {
    let item: WallpaperManifestItem?

    private enum CodingKeys: String, CodingKey {
        case type, id, title, available, items, thumbnail, phone, tablet, logoTextColor
    }

    private struct FilesPayload: Decodable {
        let portrait: String?
        let landscape: String?
    }

    init(from decoder: Decoder) throws {
        item = Self.item(from: decoder)
    }

    private static func item(from decoder: Decoder) -> WallpaperManifestItem? {
        guard let container = try? decoder.container(keyedBy: CodingKeys.self),
              let id = try? container.decode(String.self, forKey: .id),
              let title = try? container.decode(String.self, forKey: .title)
        else { return nil }

        var available: WallpaperAvailability?
        if container.contains(.available) {
            // A broken date hides the item, so seasonal content never shows early.
            guard let decoded = try? container.decode(WallpaperAvailability.self, forKey: .available) else { return nil }
            available = decoded
        }

        switch try? container.decode(String.self, forKey: .type) {
        case "folder":
            let children = (try? container.decode([FailableItem].self, forKey: .items)) ?? []
            return .folder(WallpaperManifestFolder(id: id, title: title, available: available, items: children.compactMap(\.item)))
        case "image":
            return image(from: container, id: id, title: title, available: available).map(WallpaperManifestItem.image)
        default:
            return nil
        }
    }

    private static func image(from container: KeyedDecodingContainer<CodingKeys>,
                              id: String,
                              title: String,
                              available: WallpaperAvailability?) -> WallpaperManifestImage? {
        // Image IDs become folder names on the device, so an ID such as `../x` must never reach storage.
        guard getsItsOwnStorageFolder(id) else { return nil }
        guard let thumbnail = try? container.decode(String.self, forKey: .thumbnail),
              let phonePortrait = (try? container.decode(FilesPayload.self, forKey: .phone))?.portrait
        else { return nil }

        // Phones show the portrait image in landscape too, so their landscape image is never downloaded.
        let phone = WallpaperImageFiles(portrait: phonePortrait)
        // A tablet entry without a portrait image borrows the phone's and keeps its own landscape image.
        let tablet = (try? container.decode(FilesPayload.self, forKey: .tablet)).map {
            WallpaperImageFiles(portrait: $0.portrait ?? phonePortrait, landscape: $0.landscape)
        }

        // An invalid colour is dropped and the image still shows, with the default logo colour.
        let logoTextColor = (try? container.decode(String.self, forKey: .logoTextColor)).flatMap(rgb(fromHex:))

        return WallpaperManifestImage(id: id,
                                      title: title,
                                      available: available,
                                      thumbnail: thumbnail,
                                      phone: phone,
                                      tablet: tablet,
                                      logoTextColor: logoTextColor)
    }

    /// Firefox's `WallpaperFilePathProvider` removes these from a file name to get its folder,
    /// so `kenya_portrait` would share the folder `kenya`, and `.._portrait` would be stored in `..`.
    private static let firefoxFolderNameRemovedParts = ["_portrait", "_landscape", "_iPad", "_iPhone"]

    /// From Firefox's wallpaper code: the folders `WallpaperFilePathProvider.thumbnailsKey` and `metadataKey`, which its cleanup always keeps,
    /// and the IDs `Wallpaper.noAssetID`, which shows no image, and `Wallpaper.ecosiaDefault`. The rest aren't folder names.
    private static let reservedIDs: Set = ["thumbnails", "metadata", "fxDefault", "ecosia-default", ".", "..", ""]

    private static func getsItsOwnStorageFolder(_ id: String) -> Bool {
        guard !id.contains("/") else { return false }
        guard !firefoxFolderNameRemovedParts.contains(where: id.contains) else { return false }
        guard !reservedIDs.contains(id) else { return false }
        return true
    }

    /// Reads `#RRGGBB` as `0xRRGGBB`, or `nil` for any other format.
    private static func rgb(fromHex string: String) -> Int? {
        // Exactly `#` and six digits, so shorthand `#FFF` and alpha `#RRGGBBAA` are rejected.
        guard string.count == 7, string.hasPrefix("#") else { return nil }
        let digits = string.dropFirst()
        // `Int(_:radix:)` alone would also accept a sign, such as `#-12345`.
        guard digits.allSatisfy(\.isHexDigit) else { return nil }
        return Int(digits, radix: 16)
    }
}
