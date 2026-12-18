// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Combine
import Common
import Redux
import SnowplowTracker
import XCTest
@testable import Client
@testable import Ecosia

@MainActor
final class WallpaperPickerViewModelTests: XCTestCase {

    private let session = MockRoutingURLSession()
    private let store = MockEcosiaWallpaperStore()
    private let dispatchStore = MockWallpaperDispatchStore()
    private let suiteName = "WallpaperPickerViewModelTests-\(UUID().uuidString)"
    private lazy var manifestFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(suiteName, isDirectory: true)
        .appendingPathComponent("ios.v1.json")
    private var mockManifestData = Data()
    private var now = WallpaperFixtures.date()
    private let analyticsSpy = AnalyticsSpy()

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockManifestData = try WallpaperFixtures.mockManifestData
        Analytics.shared = analyticsSpy
    }

    override func tearDown() {
        Analytics.shared = Analytics()
        UserDefaults().removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: manifestFileURL.deletingLastPathComponent())
        super.tearDown()
    }

    private func makeManager() -> EcosiaWallpaperManager {
        let userDefaults = UserDefaults(suiteName: suiteName)!
        let remoteSource = WallpaperRemoteSource(manifestURL: WallpaperFixtures.manifestURL,
                                                 session: session,
                                                 userDefaults: userDefaults,
                                                 manifestFileURL: manifestFileURL,
                                                 now: { [unowned self] in self.now })
        return EcosiaWallpaperManager(remoteSource: remoteSource,
                                      store: store,
                                      device: .phone,
                                      now: { [unowned self] in self.now })
    }

    private func makeLoadedViewModel() async -> (WallpaperPickerViewModel, EcosiaWallpaperManager) {
        session.respond(to: WallpaperFixtures.manifestURL, with: mockManifestData)
        let manager = makeManager()
        await manager.checkForUpdates()
        let viewModel = WallpaperPickerViewModel(windowUUID: .XCTestDefaultUUID,
                                                 analyticsLabel: .customisationPanel,
                                                 manager: manager,
                                                 dispatchStore: dispatchStore)
        return (viewModel, manager)
    }

    private func folder(_ id: String, in entries: [WallpaperPickerViewModel.Entry]) -> WallpaperManifestFolder? {
        for entry in entries {
            if case .folder(let folder) = entry.kind, folder.id == id { return folder }
        }
        return nil
    }

    private var wallpaperChangedEvents: [Structured] {
        analyticsSpy.trackedEvents
            .compactMap { $0 as? Structured }
            .filter { $0.action == Analytics.Action.wallpaperChanged.rawValue }
    }

    private func solidEntry(in viewModel: WallpaperPickerViewModel) throws -> WallpaperPickerViewModel.Entry {
        try XCTUnwrap(viewModel.rootEntries.first { $0.kind == .solid })
    }

    func test_rootEntries_listsTheCollectionsThenSolid_withSinglePhotoFoldersSelectedDirectly() async {
        let (viewModel, _) = await makeLoadedViewModel()

        XCTAssertEqual(viewModel.rootEntries.map(\.id),
                       ["folder-ecosia-projects", "folder-abstract-nature", "image-snowy-forest", "image-top-level-image", "solid"])
        XCTAssertEqual(viewModel.rootEntries.map(\.photoCount), [nil, nil, nil, nil, nil])
    }

    func test_rootEntries_withoutAManifestShowOnlyTheBundledPhotoAndSolid() {
        let viewModel = WallpaperPickerViewModel(windowUUID: .XCTestDefaultUUID, analyticsLabel: .settings, manager: makeManager())

        XCTAssertEqual(viewModel.rootEntries.map(\.id), ["image-forest", "solid"])
    }

    func test_entries_singlePhotoFoldersAreSelectedDirectlyUnderTheFolderTitle() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))

        let entries = viewModel.entries(inFolderWithID: projects.id)

        XCTAssertEqual(entries.map(\.id), ["folder-africa", "image-spain", "image-north-america-photo"])
        XCTAssertEqual(entries.map(\.title), ["africa", "europe", "north_america"].map(WallpaperPickerViewModel.localizedTitle))
    }

    func test_entries_foldersInsideACollectionShowTheirPhotoCount() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))

        XCTAssertEqual(viewModel.entries(inFolderWithID: projects.id).map(\.photoCount), [2, nil, nil])
    }

    func test_entries_followANewerCatalog() async throws {
        let (viewModel, manager) = await makeLoadedViewModel()
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))
        let newerManifest = try WallpaperFixtures.mockManifestData(replacing: "\"id\": \"spain\"", with: "\"id\": \"madrid\"")
        session.respond(to: WallpaperFixtures.manifestURL, with: newerManifest)
        now = now.addingTimeInterval(WallpaperRemoteSource.ManifestMaxAge)

        await manager.checkForUpdates()

        XCTAssertEqual(viewModel.entries(inFolderWithID: projects.id).map(\.id),
                       ["folder-africa", "image-madrid", "image-north-america-photo"])
    }

    func test_entries_ofAFolderThatIsGoneAreEmpty() async {
        let (viewModel, _) = await makeLoadedViewModel()

        XCTAssertEqual(viewModel.entries(inFolderWithID: "not-in-the-catalog"), [])
    }

    func test_isSelected_marksThePhotoAndEveryFolderAboveIt() async throws {
        let (viewModel, manager) = await makeLoadedViewModel()
        session.respond(to: WallpaperFixtures.url("ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v2.webp"), with: WallpaperFixtures.imageData)
        try await manager.select(manager.catalog.image(withID: "kenya")!)

        let projectsEntry = try XCTUnwrap(viewModel.rootEntries.first)
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))
        let africaEntry = try XCTUnwrap(viewModel.entries(inFolderWithID: projects.id).first)
        let africa = try XCTUnwrap(folder("africa", in: viewModel.entries(inFolderWithID: projects.id)))
        let africaEntries = viewModel.entries(inFolderWithID: africa.id)

        XCTAssertTrue(viewModel.isSelected(projectsEntry))
        XCTAssertTrue(viewModel.isSelected(africaEntry))
        XCTAssertTrue(viewModel.isSelected(africaEntries[0]))
        XCTAssertFalse(viewModel.isSelected(africaEntries[1]))
        XCTAssertFalse(viewModel.isSelected(try solidEntry(in: viewModel)))
    }

    func test_selectSolid_marksSolidAndNoPhoto() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let solid = try solidEntry(in: viewModel)

        viewModel.select(solid)

        XCTAssertTrue(viewModel.isSelected(solid))
        XCTAssertFalse(viewModel.rootEntries.dropLast().contains { viewModel.isSelected($0) })
    }

    func test_selectSolid_updatesTheHomepageOfEveryWindow() async throws {
        let (viewModel, _) = await makeLoadedViewModel()

        viewModel.select(try solidEntry(in: viewModel))

        let action = try XCTUnwrap(dispatchStore.dispatchedActions.last as? WallpaperAction)
        XCTAssertEqual(action.actionType as? WallpaperActionType, .wallpaperSelected)
        XCTAssertEqual(action.windowUUID, .unavailable)
    }

    func test_select_pickingTheSamePhotoAgainDuringItsDownloadKeepsTheSpinner() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let kenyaPortraitURL = WallpaperFixtures.url("ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v2.webp")
        session.respond(to: kenyaPortraitURL, with: WallpaperFixtures.imageData)
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))
        let africa = try XCTUnwrap(folder("africa", in: viewModel.entries(inFolderWithID: projects.id)))
        let kenya = try XCTUnwrap(viewModel.entries(inFolderWithID: africa.id).first)
        let (secondDownloadGate, openSecondDownload) = AsyncStream.makeStream(of: Void.self)
        let secondDownloadStarted = expectation(description: "the second download started")
        session.onRequest = { @MainActor [session] url in
            guard url == kenyaPortraitURL else { return }
            if session.requestCount(for: url) == 1 {
                viewModel.select(kenya)
            } else {
                secondDownloadStarted.fulfill()
                for await _ in secondDownloadGate { break }
            }
        }
        let spinnerCleared = expectation(description: "the spinner was cleared")
        let observation = viewModel.$downloadingImageID.dropFirst().sink { if $0 == nil { spinnerCleared.fulfill() } }

        viewModel.select(kenya)
        await fulfillment(of: [secondDownloadStarted], timeout: 1)
        // The first download has been replaced; give it time to finish before checking the spinner.
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(viewModel.downloadingImageID, "kenya")

        openSecondDownload.yield()
        await fulfillment(of: [spinnerCleared], timeout: 1)
        observation.cancel()
        XCTAssertTrue(viewModel.isSelected(kenya))
        XCTAssertNil(viewModel.failedImageID)
    }

    func test_select_aFailedDownloadShowsTheErrorAndKeepsTheSelection() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let solid = try solidEntry(in: viewModel)
        viewModel.select(solid)
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))
        // The mock session answers 404 for Spain's images.
        let spain = viewModel.entries(inFolderWithID: projects.id)[1]
        let failed = expectation(description: "the download failed")
        let observation = viewModel.$failedImageID.dropFirst().sink { if $0 != nil { failed.fulfill() } }

        viewModel.select(spain)
        XCTAssertEqual(viewModel.downloadingImageID, "spain")
        await fulfillment(of: [failed], timeout: 1)
        observation.cancel()

        XCTAssertEqual(viewModel.failedImageID, "spain")
        XCTAssertNil(viewModel.downloadingImageID)
        XCTAssertTrue(viewModel.isSelected(solid))
        XCTAssertFalse(viewModel.isSelected(spain))
    }

    func test_selectSolid_tracksTheChangeUnderThePickersLabel() async throws {
        let (viewModel, _) = await makeLoadedViewModel()

        viewModel.select(try solidEntry(in: viewModel))

        let event = try XCTUnwrap(wallpaperChangedEvents.first)
        XCTAssertEqual(wallpaperChangedEvents.count, 1)
        XCTAssertEqual(event.category, Analytics.Category.ntp.rawValue)
        XCTAssertEqual(event.label, Analytics.Label.WallpaperPicker.customisationPanel.rawValue)
        XCTAssertEqual(event.property, EcosiaSolidWallpaper.ID)
    }

    func test_select_reselectingTheCurrentWallpaperTracksNothing() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let solid = try solidEntry(in: viewModel)

        viewModel.select(solid)
        viewModel.select(solid)

        XCTAssertEqual(wallpaperChangedEvents.count, 1)
    }

    func test_select_aDownloadedPhotoTracksItsIDOnceSelected() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        session.respond(to: WallpaperFixtures.url("ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v2.webp"), with: WallpaperFixtures.imageData)
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))
        let africa = try XCTUnwrap(folder("africa", in: viewModel.entries(inFolderWithID: projects.id)))
        let kenya = try XCTUnwrap(viewModel.entries(inFolderWithID: africa.id).first)
        let downloaded = expectation(description: "the download finished")
        let observation = viewModel.$downloadingImageID.dropFirst().sink { if $0 == nil { downloaded.fulfill() } }

        viewModel.select(kenya)
        XCTAssertTrue(wallpaperChangedEvents.isEmpty)
        await fulfillment(of: [downloaded], timeout: 1)
        observation.cancel()

        XCTAssertEqual(wallpaperChangedEvents.map(\.property), ["kenya"])
    }

    func test_select_aFailedDownloadTracksNothing() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))
        // The mock session answers 404 for Spain's images.
        let spain = viewModel.entries(inFolderWithID: projects.id)[1]
        let failed = expectation(description: "the download failed")
        let observation = viewModel.$failedImageID.dropFirst().sink { if $0 != nil { failed.fulfill() } }

        viewModel.select(spain)
        await fulfillment(of: [failed], timeout: 1)
        observation.cancel()

        XCTAssertTrue(wallpaperChangedEvents.isEmpty)
    }

    func test_localizedTitle_fallsBackToTheRawKey() {
        XCTAssertEqual(WallpaperPickerViewModel.localizedTitle("not_a_real_key"), "not_a_real_key")
    }

    func test_wallpaperTitleKeys_haveAnEnglishTranslation() throws {
        let path = try XCTUnwrap(Bundle.ecosia.path(forResource: "Ecosia", ofType: "strings", inDirectory: nil, forLocalization: "en"))
        let english = try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
        let titleKeys = String.Key.allCases.filter { "\($0)".hasPrefix("wallpaperTitle") }

        XCTAssertFalse(titleKeys.isEmpty)
        for key in titleKeys {
            XCTAssertNotNil(english[key.rawValue], "Missing English translation for \(key.rawValue)")
        }
        XCTAssertEqual(english[String.Key.wallpaperTitleNorthAmerica.rawValue], "North America")
    }

    func test_thumbnail_isBundledForForestAndDownloadedOtherwise() async throws {
        let (viewModel, _) = await makeLoadedViewModel()
        let abstractNature = try XCTUnwrap(folder("abstract-nature", in: viewModel.rootEntries))
        let projects = try XCTUnwrap(folder("ecosia-projects", in: viewModel.rootEntries))

        let forest = viewModel.entries(inFolderWithID: abstractNature.id)[0]
        let spain = viewModel.entries(inFolderWithID: projects.id)[1]

        XCTAssertEqual(forest.thumbnail, .bundled(assetName: try XCTUnwrap(Wallpaper.ecosiaForest.bundledAssetName)))
        guard case .image(let spainImage) = spain.kind else { return XCTFail("Spain isn't an image: \(spain.kind)") }
        XCTAssertEqual(spain.thumbnail, .downloaded(WallpaperThumbnail(spainImage)))
    }
}

private final class MockWallpaperDispatchStore: DispatchStore {
    private(set) var dispatchedActions: [Action] = []

    func dispatch(_ action: Action) {
        dispatchedActions.append(action)
    }

    // The picker dispatches classic actions only.
    func dispatch(_ action: ModernAction, forWindowUUID windowUUID: WindowUUID) {}
}
