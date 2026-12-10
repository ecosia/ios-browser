// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

final class EcosiaNavigationActionsBuilderTests: XCTestCase {
    // While editing, the back arrow (cancel edit) replaces back and forward.
    func testGetActions_whenEditing_returnsOnlyCancelEditAction() {
        let actions = NavigationActionsBuilder.getActions(
            isShowingNavigationToolbar: false,
            canGoBack: true,
            canGoForward: true,
            isEditing: true
        )

        XCTAssertEqual(actions.count, 1)
        XCTAssertEqual(actions[0].actionType, .cancelEdit)
    }

    // NTP history button uses the Ecosia icon with its circle, untinted.
    // Since 160.1 the actions are built by NavigationActionsBuilder instead of being kept in the state.
    func test_navigationToolbarActions_onHomePage_historyButtonUsesUntintedEcosiaIcon() {
        let actions = navigationToolbarActions(isHomepage: true)

        XCTAssertEqual(actions[2].actionType, .history)
        XCTAssertEqual(actions[2].iconName, "nav-history")
        XCTAssertFalse(actions[2].templateModeForImage)
    }

    // Only the NTP history icon skips tinting
    func test_navigationToolbarActions_onWebsite_allIconsAreTinted() {
        let actions = navigationToolbarActions(isHomepage: false)

        XCTAssertTrue(actions.allSatisfy { $0.templateModeForImage })
    }

    // MARK: - Helpers

    // Navigation toolbar actions as the toolbar builds them for the NTP or a website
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
}
