// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Redux
import ToolbarKit
import XCTest
@testable import Client

/// The NTP half of `ToolbarBorderBehaviorTests`: input actions go through the real store, middleware and reducers,
/// and the borders are read from the `AddressToolbarContainerLens`.
@MainActor
final class EcosiaToolbarBorderBehaviorTests: XCTestCase {
    private let windowUUID: WindowUUID = .XCTestDefaultUUID
    private var middleware: ToolbarMiddleware!
    private var windowManager: MockWindowManager!
    private var tabManager: MockTabManager!
    private var profile: MockProfile!

    override func setUp() async throws {
        try await super.setUp()
        tabManager = MockTabManager()
        profile = makeProfile()
        windowManager = MockWindowManager(wrappedManager: WindowManagerImplementation(), tabManager: tabManager)
        DependencyHelperMock().bootstrapDependencies(injectedWindowManager: windowManager,
                                                     injectedTabManager: tabManager)
        middleware = ToolbarMiddleware(
            toolbarTelemetry: ToolbarTelemetry(gleanWrapper: MockGleanWrapper()),
            profile: profile,
            summarizerConfigFactory: MockSummarizerConfigFactory(),
            recentSearchProvider: MockRecentSearchProvider(),
            featureFlagsProvider: MockNimbusFeatureFlags(),
            userPreferences: MockUserFeaturePreferences(),
            searchEnginesManager: MockSearchEnginesManager(),
            windowManager: windowManager
        )
        StoreTestUtilityHelper.setupStore(with: makeAppState(), middlewares: [middleware.toolbarProvider])
    }

    override func tearDown() async throws {
        middleware = nil
        tabManager = nil
        profile = nil
        windowManager = nil
        DependencyHelperMock().reset()
        StoreTestUtilityHelper.resetStore()
        try await super.tearDown()
    }

    // No navigation toolbar border on the NTP, where the wallpaper separates it (MOB-5372)
    func testLoad_atTop_onHomepage_showsNoNavBorder() {
        store.dispatch(GeneralBrowserMiddlewareAction(
            toolbarPosition: .top,
            windowUUID: windowUUID,
            actionType: GeneralBrowserMiddlewareActionType.browserDidLoad))

        let lens = AddressToolbarContainerLens(appState: store.state, uuid: windowUUID)
        let toolbarState = store.state.componentState(ToolbarState.self, for: .toolbar, window: windowUUID)
        XCTAssertEqual(toolbarState?.toolbarPosition, .top)
        XCTAssertEqual(lens.addressBorderPosition, AddressToolbarBorderPosition.none)
        XCTAssertFalse(lens.displayNavBorder)
    }

    // MARK: - Helpers

    private func makeAppState() -> AppState {
        return AppState(
            presentedComponents: PresentedComponentsState(
                components: [
                    .browserViewController(BrowserViewControllerState(windowUUID: windowUUID)),
                    .toolbar(ToolbarState(windowUUID: windowUUID))
                ]
            )
        )
    }
}
