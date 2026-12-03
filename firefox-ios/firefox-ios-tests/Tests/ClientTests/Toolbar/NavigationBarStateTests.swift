// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Redux
import XCTest
import Common

@testable import Client

final class NavigationBarStateTests: XCTestCase, StoreTestUtility {
    let storeUtilityHelper = StoreTestUtilityHelper()
    let windowUUID: WindowUUID = .XCTestDefaultUUID
    var mockStore: MockStoreForMiddleware<AppState>!

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()

        // We must reset the global mock store prior to each test
        setupStore()
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        resetStore()
        try await super.tearDown()
    }

    func tests_initialState_returnsExpectedState() {
        let initialState = createSubject()

        XCTAssertEqual(initialState.windowUUID, windowUUID)
        XCTAssertEqual(initialState.middleButton, .newTab)
        XCTAssertFalse(initialState.displayBorder)
    }

    func test_didLoadToolbarsAction_returnsExpectedState() {
        let initialState = createSubject()
        let reducer = navigationBarReducer()

        let newState = reducer.legacyReducer(
            initialState,
            ToolbarAction(
                toolbarPosition: .bottom,
                toolbarLayout: .version1,
                isTranslucent: true,
                addressBorderPosition: .none,
                displayNavBorder: true,
                middleButton: .newTab,
                windowUUID: windowUUID,
                actionType: ToolbarActionType.didLoadToolbars
            )
        )

        XCTAssertEqual(newState.windowUUID, windowUUID)
        XCTAssertEqual(newState.displayBorder, true)
        XCTAssertEqual(newState.middleButton, .newTab)
    }

    func test_borderPositionChangedAction_returnsExpectedState() {
        let initialState = createSubject()
        let reducer = navigationBarReducer()

        let newState = reducer.legacyReducer(
            initialState,
            ToolbarAction(
                addressBorderPosition: .top,
                displayNavBorder: true,
                windowUUID: windowUUID,
                actionType: ToolbarActionType.borderPositionChanged
            )
        )

        XCTAssertEqual(newState.windowUUID, windowUUID)
        XCTAssertEqual(newState.displayBorder, true)
    }

    func test_toolbarPositionChangedAction_returnsExpectedState() {
        let initialState = createSubject()
        let reducer = navigationBarReducer()

        let newState = reducer.legacyReducer(
            initialState,
            ToolbarAction(
                toolbarPosition: .top,
                addressBorderPosition: .bottom,
                displayNavBorder: true,
                windowUUID: windowUUID,
                actionType: ToolbarActionType.toolbarPositionChanged
            )
        )

        XCTAssertEqual(newState.windowUUID, windowUUID)
        XCTAssertEqual(newState.displayBorder, true)
    }

    func test_navigationMiddleButtonDidChangeAction_updatesMiddleButton() {
        let initialState = createSubject()
        let reducer = navigationBarReducer()

        let newState = reducer.legacyReducer(
            initialState,
            ToolbarAction(
                middleButton: .home,
                windowUUID: windowUUID,
                actionType: ToolbarActionType.navigationMiddleButtonDidChange
            )
        )

        XCTAssertEqual(newState.windowUUID, windowUUID)
        XCTAssertEqual(newState.middleButton, .home)
    }

    // Ecosia: NTP history button uses the Ecosia icon with its circle, untinted.
    // Since 160.1 the actions are built by NavigationActionsBuilder instead of being kept in the state.
    func test_navigationToolbarActions_onHomePage_historyButtonUsesUntintedEcosiaIcon() {
        let actions = navigationToolbarActions(isHomepage: true)

        XCTAssertEqual(actions[2].actionType, .history)
        XCTAssertEqual(actions[2].iconName, "nav-history")
        XCTAssertFalse(actions[2].templateModeForImage)
    }

    // Ecosia: Only the NTP history icon skips tinting
    func test_navigationToolbarActions_onWebsite_allIconsAreTinted() {
        let actions = navigationToolbarActions(isHomepage: false)

        XCTAssertTrue(actions.allSatisfy { $0.templateModeForImage })
    }

    // MARK: - Private
    private func createSubject() -> NavigationBarState {
        return NavigationBarState(windowUUID: windowUUID)
    }

    private func navigationBarReducer() -> Reducer<NavigationBarState> {
        return NavigationBarState.reducer
    }

    // Ecosia: Navigation toolbar actions as the toolbar builds them for the NTP or a website
    private func navigationToolbarActions(isHomepage: Bool) -> [ToolbarActionConfiguration] {
        return NavigationActionsBuilder.getNavigationToolbarActions(
            isHomepage: isHomepage,
            canGoBack: false,
            canGoForward: false,
            middleButton: .newTab,
            toolbarLayout: .version1,
            tabTrayButtonStyle: .number,
            numberOfTabs: 1,
            showWarningBadge: false,
            previousTabScreenshot: nil,
            nextTabScreenshot: nil,
            isPrivateMode: false,
            isNovaDesignEnabled: false
        )
    }

    // MARK: StoreTestUtility
    func setupAppState() -> AppState {
        return AppState(
            presentedComponents: PresentedComponentsState(
                components: [
                    .browserViewController(
                        BrowserViewControllerState(
                            windowUUID: windowUUID
                        )
                    ),
                    .toolbar(
                        ToolbarState(
                            windowUUID: windowUUID
                        )
                    )
                ]
            )
        )
    }
}
