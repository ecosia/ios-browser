// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import SnapshotTesting
import SwiftUI
import XCTest
import Common
import Redux
@testable import Ecosia
@testable import Client

/// The catalog comes from a saved manifest, so nothing is fetched. Remote thumbnails are on another host than the
/// manifest, so they can't be downloaded and render as the tile placeholder. Forest is bundled, so its thumbnail is a real image.
final class NTPWallpaperPickerSnapshotTests: SnapshotBaseTests {

    private static let EnglishOnly = [Locale(identifier: "en")]
    private static let ManifestURL = URL(string: "https://cdn.wallpapers.invalid/wallpapers/v1/ios.v1.json")!

    private let session = MockRoutingURLSession()
    private let suiteName = "NTPWallpaperPickerSnapshotTests-\(UUID().uuidString)"
    private var hostingControllers: [UIViewController] = []
    private lazy var manifestFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
        .appendingPathComponent(WallpaperManifest.FileName)

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: manifestFileURL.deletingLastPathComponent())
        super.tearDown()
    }

    func testWallpaperPicker_topLevel() throws {
        let viewModel = try makeViewModel(currentWallpaperID: "kenya")

        SnapshotTestHelper.assertSnapshot(
            initializingWith: { self.makeHostingController(viewModel: viewModel, folderID: nil, title: .localized(.wallpaper)) },
            locales: Self.EnglishOnly,
            drawsViewHierarchy: true
        )
    }

    func testWallpaperPicker_ecosiaProjects() throws {
        let viewModel = try makeViewModel(currentWallpaperID: "kenya")

        SnapshotTestHelper.assertSnapshot(
            initializingWith: {
                self.makeHostingController(viewModel: viewModel,
                                           folderID: "ecosia-projects",
                                           title: .localized(.wallpaperTitleEcosiaProjects))
            },
            locales: Self.EnglishOnly,
            drawsViewHierarchy: true
        )
    }

    func testWallpaperPicker_folderWithADownloadingPhoto() throws {
        let viewModel = try makeViewModel(currentWallpaperID: "kenya")
        let ethiopia = try XCTUnwrap(viewModel.entries(inFolderWithID: "africa").dropFirst().first)
        // Holds the download open, so the tile shows the spinner while the snapshot is taken.
        let (heldDownload, releaseHeldDownload) = AsyncStream.makeStream(of: Void.self)
        session.onRequest = { _ in
            for await _ in heldDownload { break }
        }
        viewModel.select(ethiopia)

        SnapshotTestHelper.assertSnapshot(
            initializingWith: {
                self.makeHostingController(viewModel: viewModel, folderID: "africa", title: .localized(.wallpaperTitleAfrica))
            },
            locales: Self.EnglishOnly,
            drawsViewHierarchy: true
        )

        // End the download while the views can still resolve their theme; tearDown resets the dependencies.
        let downloadEnded = expectation(description: "the held download ended")
        let observation = viewModel.$downloadingImageID.sink { if $0 == nil { downloadEnded.fulfill() } }
        releaseHeldDownload.finish()
        wait(for: [downloadEnded], timeout: 2)
        observation.cancel()
    }
}

private extension NTPWallpaperPickerSnapshotTests {

    func makeViewModel(currentWallpaperID: String) throws -> WallpaperPickerViewModel {
        try FileManager.default.createDirectory(at: manifestFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(Self.Manifest.utf8).write(to: manifestFileURL)
        let store = MockEcosiaWallpaperStore()
        store.currentWallpaper = Wallpaper(id: currentWallpaperID, textColor: nil, cardColor: nil, logoTextColor: nil)
        store.hasStoredWallpaper = true
        let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let remoteSource = WallpaperRemoteSource(manifestURL: Self.ManifestURL,
                                                 session: session,
                                                 userDefaults: userDefaults,
                                                 manifestFileURL: manifestFileURL)
        let manager = EcosiaWallpaperManager(remoteSource: remoteSource, store: store, device: .phone)
        return WallpaperPickerViewModel(windowUUID: .snapshotTestDefaultUUID,
                                        analyticsLabel: .settings,
                                        manager: manager,
                                        dispatchStore: NoopDispatchStore())
    }

    /// A screen in the picker's navigation stack, so folder tiles render as enabled links; `nil` is the top level.
    /// The controllers are kept for the test case's lifetime: freeing a hosted scroll view after the helper's window
    /// is gone crashes the next test.
    func makeHostingController(viewModel: WallpaperPickerViewModel, folderID: String?, title: String) -> UIViewController {
        let screen = NavigationView {
            WallpaperGridScreen(title: title, folderID: folderID, onClose: {})
        }
        .navigationViewStyle(.stack)
        .environmentObject(viewModel)
        let controller = UIHostingController(rootView: screen)
        controller.view.bounds = CGRect(origin: .zero, size: DeviceType.iPhone16Pro_Portrait.config.size ?? .zero)
        hostingControllers.append(controller)
        return controller
    }

    /// The live catalog's structure: continents with one photo are picked directly, the others are folders.
    static let Manifest = """
    {"items": [
      \(folder("ecosia-projects", "ecosia_projects", [
        folder("africa", "africa", [image("kenya"), image("ethiopia"), image("madagascar"), image("tanzania")]),
        folder("asia", "asia", [image("india"), image("indonesia")]),
        folder("europe", "europe", [image("spain")]),
        folder("north-america", "north_america", [image("north-america-photo")]),
        folder("oceania", "oceania", [image("australia")]),
        folder("south-america", "south_america", [image("brazil"), image("colombia"), image("peru")])
      ])),
      \(folder("abstract-nature", "abstract_nature", [image("forest"), image("mountain"), image("leaf"), image("wood")]))
    ]}
    """

    static func folder(_ id: String, _ title: String, _ items: [String]) -> String {
        #"{"type": "folder", "id": "\#(id)", "title": "\#(title)", "items": [\#(items.joined(separator: ","))]}"#
    }

    static func image(_ id: String) -> String {
        #"{"type": "image", "id": "\#(id)", "title": "\#(id.replacingOccurrences(of: "-", with: "_"))", "#
            + #""thumbnail": "https://thumbnails.invalid/\#(id).webp", "phone": {"portrait": "\#(id)_phone_portrait.v1.webp"}}"#
    }
}

private struct NoopDispatchStore: DispatchStore {
    func dispatch(_ action: Action) {}
    func dispatch(_ action: ModernAction, forWindowUUID windowUUID: WindowUUID) {}
}
