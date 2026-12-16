// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit

/// The downloaded image data for a wallpaper's `WallpaperImageFiles`.
public struct WallpaperImages: Sendable {
    public let portrait: Data
    public let landscape: Data?
}

/// Fetches the wallpaper manifest and images from the CDN, keeping the last good manifest on disk.
@MainActor
public final class WallpaperRemoteSource {
    enum DownloadError: Error {
        case badResponse(URL, status: Int?)
        case notAnImage(URL)
        case invalidPath(String)
    }

    private enum Keys {
        static let LastManifestFetch = "ecosia.wallpapers.lastManifestFetch"
    }

    static let ManifestMaxAge: TimeInterval = 24 * 60 * 60
    static let FirstRetryDelay: TimeInterval = 60

    public private(set) var manifest: WallpaperManifest?

    private let manifestURL: URL
    private let session: URLSessionProtocol
    private let userDefaults: UserDefaults
    private let manifestFileURL: URL?
    private let now: () -> Date
    private var isUpdatingManifest = false
    private var failedFetchCount = 0
    private var lastFailedFetch = Date.distantPast

    public init(manifestURL: URL = EcosiaEnvironment.current.urlProvider.wallpaperManifest,
                session: URLSessionProtocol = WallpaperRemoteSource.defaultSession,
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

    nonisolated public static let defaultSession: URLSession = {
        let configuration = URLSessionConfiguration.default
        // The manifest and images are kept on disk already, so an HTTP cache would only serve stale or duplicate copies.
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    /// Where Ecosia keeps the wallpaper downloads that Firefox doesn't read; the full-size images stay where Firefox's NTP reads them.
    nonisolated public static var ecosiaDirectoryURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ecosia", isDirectory: true)
            .appendingPathComponent("wallpapers", isDirectory: true)
    }

    nonisolated public static var defaultManifestFileURL: URL? {
        ecosiaDirectoryURL?.appendingPathComponent(WallpaperManifest.FileName)
    }

    nonisolated public func imageURL(for path: String) -> URL? {
        // A blank path is a valid relative reference, so it would resolve to the manifest's folder instead of an image.
        guard !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard let url = URL(string: path, relativeTo: manifestURL)?.absoluteURL else { return nil }
        // Images only come from the manifest's CDN, even if the manifest lists an absolute URL elsewhere.
        guard url.host == manifestURL.host else { return nil }
        return url
    }

    // MARK: - Manifest

    /// Fetches the manifest when there is none or it is over a day old; returns whether a new one was fetched.
    public func updateManifestIfOutdated() async -> Bool {
        // A caller arriving mid-fetch gets false: the caller already fetching acts on the new manifest.
        guard !isUpdatingManifest else { return false }
        guard manifest == nil || isManifestOutdated else { return false }
        // After a failed fetch, wait before trying again so a CDN outage isn't requested on every call.
        guard isRetryDelayOver else { return false }

        isUpdatingManifest = true
        defer { isUpdatingManifest = false }

        let data: Data
        do {
            data = try await fetch(manifestURL)
            manifest = try JSONDecoder().decode(WallpaperManifest.self, from: data)
        } catch {
            EcosiaLogger.error("Wallpaper manifest could not be updated, keeping the last good one: \(error)")
            failedFetchCount += 1
            lastFailedFetch = now()
            return false
        }

        failedFetchCount = 0
        userDefaults.set(now(), forKey: Keys.LastManifestFetch)
        // Saving is best-effort: without a saved file, the next launch has no manifest and fetches again.
        await Self.saveManifest(data, to: manifestFileURL)
        return true
    }

    private var isManifestOutdated: Bool {
        guard let lastFetch = userDefaults.object(forKey: Keys.LastManifestFetch) as? Date else { return true }
        return now().timeIntervalSince(lastFetch) >= Self.ManifestMaxAge
    }

    private var isRetryDelayOver: Bool {
        guard failedFetchCount > 0 else { return true }
        let retryDelay = min(Self.FirstRetryDelay * pow(2, Double(failedFetchCount - 1)), Self.ManifestMaxAge)
        return now().timeIntervalSince(lastFailedFetch) >= retryDelay
    }

    private func loadSavedManifest() -> WallpaperManifest? {
        guard let manifestFileURL, let data = try? Data(contentsOf: manifestFileURL) else { return nil }
        return try? JSONDecoder().decode(WallpaperManifest.self, from: data)
    }

    /// Runs off the main actor so the file write doesn't block the UI.
    nonisolated private static func saveManifest(_ data: Data, to fileURL: URL?) async {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            EcosiaLogger.error("Wallpaper manifest could not be saved: \(error.localizedDescription)")
        }
    }

    // MARK: - Images

    /// Fetches every image before returning any, so a failed download leaves the caller's last good images alone.
    nonisolated public func fetchImages(_ files: WallpaperImageFiles) async throws -> WallpaperImages {
        async let portrait = fetchImage(files.portrait)
        guard let landscapePath = files.landscape else {
            return WallpaperImages(portrait: try await portrait, landscape: nil)
        }
        async let landscape = fetchImage(landscapePath)
        return try await WallpaperImages(portrait: portrait, landscape: landscape)
    }

    /// Fetches an image from the manifest's CDN and checks it decodes, so a broken file is never saved.
    nonisolated public func fetchImage(_ path: String) async throws -> Data {
        guard let url = imageURL(for: path) else { throw DownloadError.invalidPath(path) }
        let data = try await fetch(url)
        guard UIImage(data: data) != nil else { throw DownloadError.notAnImage(url) }
        return data
    }

    nonisolated private func fetch(_ url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        let status = (response as? HTTPURLResponse)?.statusCode
        guard let status, (200..<300).contains(status) else {
            throw DownloadError.badResponse(url, status: status)
        }
        return data
    }
}
