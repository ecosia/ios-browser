// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit

/// Fetches the wallpaper manifest and images from the CDN, keeping the last good manifest on disk.
@MainActor
public final class WallpaperRemoteSource {
    enum DownloadError: Error {
        case badResponse(URL)
        case notAnImage(URL)
        case invalidPath(String)
    }

    public struct Images: Sendable {
        public let portrait: Data
        public let landscape: Data?
    }

    private enum Keys {
        static let LastManifestFetch = "ecosia.wallpapers.lastManifestFetch"
    }

    static let ManifestMaxAge: TimeInterval = 24 * 60 * 60

    public private(set) var manifest: WallpaperManifest?

    private let manifestURL: URL
    private let session: URLSessionProtocol
    private let userDefaults: UserDefaults
    private let manifestFileURL: URL?
    private let now: () -> Date
    private var isUpdatingManifest = false

    public init(manifestURL: URL = EcosiaEnvironment.current.urlProvider.wallpaperManifest,
                session: URLSessionProtocol = URLSession.shared,
                userDefaults: UserDefaults = .standard,
                manifestFileURL: URL? = WallpaperRemoteSource.defaultManifestFileURL,
                now: @escaping () -> Date = Date.init) {
        self.manifestURL = manifestURL
        self.session = session
        self.userDefaults = userDefaults
        self.manifestFileURL = manifestFileURL
        self.now = now
        manifest = loadSavedManifest()
    }

    nonisolated public static var defaultManifestFileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ecosia-wallpapers", isDirectory: true)
            .appendingPathComponent("ios.v1.json")
    }

    nonisolated public func url(for path: String) -> URL? {
        URL(string: path, relativeTo: manifestURL)?.absoluteURL
    }

    // MARK: - Manifest

    /// Fetches the manifest when there is none or it is over a day old; returns whether a new one was fetched.
    public func updateManifestIfOutdated() async -> Bool {
        // A caller arriving mid-fetch gets false: the caller already fetching acts on the new manifest.
        guard !isUpdatingManifest else { return false }
        guard manifest == nil || isManifestOutdated else { return false }

        isUpdatingManifest = true
        defer { isUpdatingManifest = false }

        guard let data = try? await fetch(manifestURL) else {
            EcosiaLogger.error("Wallpaper manifest fetch failed; keeping the last good manifest")
            return false
        }
        guard let fetchedManifest = try? JSONDecoder().decode(WallpaperManifest.self, from: data) else {
            EcosiaLogger.error("Wallpaper manifest could not be decoded; keeping the last good manifest")
            return false
        }

        manifest = fetchedManifest
        // Saving is best-effort: without a saved file, the next launch has no manifest and fetches again.
        saveManifest(data)
        userDefaults.set(now(), forKey: Keys.LastManifestFetch)
        return true
    }

    private var isManifestOutdated: Bool {
        guard let lastFetch = userDefaults.object(forKey: Keys.LastManifestFetch) as? Date else { return true }
        return now().timeIntervalSince(lastFetch) >= Self.ManifestMaxAge
    }

    private func loadSavedManifest() -> WallpaperManifest? {
        guard let manifestFileURL, let data = try? Data(contentsOf: manifestFileURL) else { return nil }
        return try? JSONDecoder().decode(WallpaperManifest.self, from: data)
    }

    private func saveManifest(_ data: Data) {
        guard let manifestFileURL else { return }
        do {
            try FileManager.default.createDirectory(at: manifestFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: manifestFileURL, options: .atomic)
        } catch {
            EcosiaLogger.error("Wallpaper manifest could not be saved: \(error.localizedDescription)")
        }
    }

    // MARK: - Images

    /// Fetches every image before returning any, so a failed download leaves the caller's last good images alone.
    nonisolated public func fetchImages(_ files: WallpaperImageFiles) async throws -> Images {
        async let portrait = fetchImage(files.portrait)
        guard let landscapePath = files.landscape else {
            return Images(portrait: try await portrait, landscape: nil)
        }
        async let landscape = fetchImage(landscapePath)
        return try await Images(portrait: portrait, landscape: landscape)
    }

    nonisolated private func fetchImage(_ path: String) async throws -> Data {
        guard let url = url(for: path) else { throw DownloadError.invalidPath(path) }
        let data = try await fetch(url)
        guard UIImage(data: data) != nil else { throw DownloadError.notAnImage(url) }
        return data
    }

    nonisolated private func fetch(_ url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
            throw DownloadError.badResponse(url)
        }
        return data
    }
}
