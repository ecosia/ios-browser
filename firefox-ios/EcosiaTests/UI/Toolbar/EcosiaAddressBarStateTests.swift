// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Redux
import XCTest
import Common
@testable import Client
// swiftlint:disable implicitly_unwrapped_optional

@MainActor
final class EcosiaAddressBarStateTests: XCTestCase, StoreTestUtility {
    var mockStore: MockStoreForMiddleware<AppState>!
    let windowUUID: WindowUUID = .XCTestDefaultUUID

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies(injectedTabManager: MockTabManager())
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        resetStore()
        try await super.tearDown()
    }

    // Setting the search term while typing keeps `didStartTyping` and leaves the keyboard request alone
    // (MOB-4580), now that Firefox 162.0 sets the term through `searchTermDidSet`.
    func test_searchTermDidSetAction_whileTyping_preservesTypingAndKeyboardState() {
        setupStore()
        let initialState = AddressBarState(windowUUID: windowUUID)
            .copy(shouldShowKeyboard: false)
            .copy(didStartTyping: true)

        let newState = AddressBarState.reducer.modernReducer(
            initialState,
            ToolbarModernAction.searchTermDidSet(searchTerm: "trees"),
            windowUUID
        )

        XCTAssertEqual(newState.searchTerm, "trees")
        XCTAssertTrue(newState.isEditing)
        XCTAssertTrue(newState.didStartTyping)
        XCTAssertFalse(newState.shouldShowKeyboard)
    }

    // MARK: StoreTestUtility
    func setupAppState() -> AppState {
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
// swiftlint:enable implicitly_unwrapped_optional
