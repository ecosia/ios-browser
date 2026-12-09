// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import XCTest
@testable import Client

/// MOB-5252: the tab tray selector uses Ecosia's tokens, so the selected pill shows in dark mode.
@MainActor
final class TabTraySelectorColorsTests: XCTestCase {
    private let themes: [Theme] = [EcosiaLightTheme(), EcosiaDarkTheme()]

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    func testSelectedPill_usesButtonBackgroundSecondary() {
        for theme in themes {
            let subject = TabTraySelectorView(selectedIndex: 0, theme: theme, buttonTitles: ["Private", "Tabs"])

            subject.applyTheme(theme: theme)

            XCTAssertEqual(subject.selectionBackgroundView.backgroundColor,
                           theme.colors.ecosia.buttonBackgroundSecondary)
        }
    }

    func testPressedLabel_usesTextSecondary() {
        for theme in themes {
            let subject = TabTraySelectorButton()
            subject.configuration = .plain()

            subject.applyTheme(theme: theme)
            subject.isHighlighted = true
            subject.updateConfiguration()

            XCTAssertEqual(subject.configuration?.baseForegroundColor, theme.colors.ecosia.textSecondary)
        }
    }
}
