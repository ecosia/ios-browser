// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import ToolbarKit
import XCTest

@MainActor
final class NavigationToolbarContainerBackgroundTests: XCTestCase {
    private let theme = EcosiaLightTheme()

    func testApplyTheme_withPrimaryBackground_paintsContainerAndToolbarPrimary() {
        let subject = createSubject()
        subject.hasPrimaryBackground = true

        subject.applyTheme(theme: theme)

        XCTAssertEqual(subject.backgroundColor, theme.colors.ecosia.backgroundPrimary)
        XCTAssertEqual(toolbar(in: subject)?.backgroundColor, theme.colors.ecosia.backgroundPrimary)
    }

    func testApplyTheme_withoutPrimaryBackground_keepsSurfaceColour() {
        let subject = createSubject()

        subject.applyTheme(theme: theme)

        XCTAssertEqual(subject.backgroundColor, theme.colors.layerSurfaceLow)
        XCTAssertEqual(toolbar(in: subject)?.backgroundColor, theme.colors.layerSurfaceLow)
    }

    func testApplyTheme_afterLeavingPrimaryBackground_restoresSurfaceColour() {
        let subject = createSubject()
        subject.hasPrimaryBackground = true
        subject.applyTheme(theme: theme)

        subject.hasPrimaryBackground = false
        subject.applyTheme(theme: theme)

        XCTAssertEqual(subject.backgroundColor, theme.colors.layerSurfaceLow)
        XCTAssertEqual(toolbar(in: subject)?.backgroundColor, theme.colors.layerSurfaceLow)
    }

    // MARK: - Helpers

    private func createSubject() -> NavigationToolbarContainer {
        let subject = NavigationToolbarContainer(frame: .zero)
        // Ecosia: Firefox's shared MockToolbarHelper; Reduce Transparency on means no blur
        let toolbarHelper = MockToolbarHelper()
        toolbarHelper.reduceTransparencyEnabled = true
        subject.toolbarHelper = toolbarHelper
        return subject
    }

    private func toolbar(in container: NavigationToolbarContainer) -> BrowserNavigationToolbar? {
        container.subviews.compactMap { $0 as? BrowserNavigationToolbar }.first
    }
}
