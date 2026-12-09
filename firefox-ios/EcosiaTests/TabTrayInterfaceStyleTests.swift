// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import XCTest

/// MOB-5375: the private tab tray keeps the theme's interface style, as on main, instead of forcing dark.
@MainActor
final class TabTrayInterfaceStyleTests: XCTestCase {
    override func setUp() {
        super.setUp()
        DependencyHelperMock().bootstrapDependencies()
    }

    override func tearDown() {
        DependencyHelperMock().reset()
        super.tearDown()
    }

    func testPrivatePanel_inLightTheme_keepsLightStyle() {
        let navigationController = makeTray(panelType: .privateTabs)

        XCTAssertEqual(navigationController.overrideUserInterfaceStyle, .light)
    }

    func testTabsPanel_inLightTheme_keepsLightStyle() {
        let navigationController = makeTray(panelType: .tabs)

        XCTAssertEqual(navigationController.overrideUserInterfaceStyle, .light)
    }

    private func makeTray(panelType: TabTrayPanelType) -> UINavigationController {
        let subject = TabTrayViewController(panelType: panelType, windowUUID: .XCTestDefaultUUID)
        let dragAndDrop = MockTabDisplayViewDragAndDropInteraction()
        subject.childPanelControllers = [false, true].map { isPrivate in
            let panel = TabDisplayPanelViewController(isPrivateMode: isPrivate,
                                                      windowUUID: .XCTestDefaultUUID,
                                                      dragAndDropDelegate: dragAndDrop)
            return ThemedNavigationController(rootViewController: panel, windowUUID: .XCTestDefaultUUID)
        }
        subject.setupOpenPanel(panelType: panelType)
        let navigationController = DismissableNavigationViewController(rootViewController: subject)

        subject.applyTheme()

        return navigationController
    }
}
