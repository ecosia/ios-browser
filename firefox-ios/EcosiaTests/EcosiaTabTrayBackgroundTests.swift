// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import XCTest

/// MOB-5375: behind the empty private panel the tab tray takes Ecosia's dark incognito colour, so iOS 26's
/// bottom edge effect doesn't fade to light grey in light mode.
final class EcosiaTabTrayBackgroundTests: XCTestCase {
    func testEmptyPrivatePanel_usesIncognitoColour() {
        let theme = EcosiaLightTheme()

        let subject = EcosiaTabTrayBackground(theme: theme, isEmptyPrivatePanel: true)

        XCTAssertEqual(subject.view, theme.colors.ecosia.backgroundNeutralTertiary)
        XCTAssertEqual(subject.panelContainer, theme.colors.ecosia.backgroundNeutralTertiary)
    }

    func testOtherPanels_useTrayLayers() {
        let theme = EcosiaLightTheme()

        let subject = EcosiaTabTrayBackground(theme: theme, isEmptyPrivatePanel: false)

        XCTAssertEqual(subject.view, theme.colors.layer1)
        XCTAssertEqual(subject.panelContainer, theme.isNova ? theme.colors.layer1 : theme.colors.layer3)
    }

    func testMixed_atEnds_returnsEachBackground() {
        let tabs = EcosiaTabTrayBackground(view: .white, panelContainer: .white)
        let emptyPrivate = EcosiaTabTrayBackground(view: .black, panelContainer: .black)

        XCTAssertEqual(EcosiaTabTrayBackground.mixed(from: tabs, to: emptyPrivate, progress: 0), tabs)
        XCTAssertEqual(EcosiaTabTrayBackground.mixed(from: tabs, to: emptyPrivate, progress: 1), emptyPrivate)
    }

    func testMixed_halfway_blendsColours() {
        let tabs = EcosiaTabTrayBackground(view: UIColor(white: 1, alpha: 1), panelContainer: UIColor(white: 1, alpha: 1))
        let emptyPrivate = EcosiaTabTrayBackground(view: UIColor(white: 0, alpha: 1),
                                                   panelContainer: UIColor(white: 0, alpha: 1))

        let subject = EcosiaTabTrayBackground.mixed(from: tabs, to: emptyPrivate, progress: 0.5)

        var red: CGFloat = 0
        subject.view.getRed(&red, green: nil, blue: nil, alpha: nil)
        XCTAssertEqual(red, 0.5, accuracy: 0.01)
    }
}
