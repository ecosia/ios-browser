// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import ComponentLibrary
import UIKit
import XCTest
@testable import Client

/// Settings switches outside `BoolSetting` use the same Ecosia switch tokens as `BoolSetting`.
@MainActor
final class SettingsSwitchTintTests: XCTestCase {
    private let themes: [Theme] = [EcosiaLightTheme(), EcosiaDarkTheme()]

    func testToggle_usesEcosiaSwitchTokens() throws {
        for theme in themes {
            let subject = TranslationToggleCell()
            subject.configure(
                title: "Translations",
                isOn: true,
                accessibilityIdentifier: nil,
                target: nil,
                action: #selector(UIView.layoutSubviews),
                theme: theme
            )

            let toggle = try XCTUnwrap(findSwitch(in: subject))
            XCTAssertEqual(toggle.onTintColor, theme.colors.ecosia.switchKnobActive)
            XCTAssertEqual(toggle.tintColor, theme.colors.ecosia.switchKnobDisabled)
        }
    }

    func testThemedSwitch_usesEcosiaSwitchTokens() {
        for theme in themes {
            let subject = ThemedSwitch()
            subject.applyTheme(theme: theme)

            subject.isOn = true
            XCTAssertEqual(subject.onTintColor, theme.colors.ecosia.switchKnobActive)

            subject.isOn = false
            XCTAssertEqual(subject.tintColor, theme.colors.ecosia.switchKnobDisabled)

            subject.isEnabled = false
            XCTAssertEqual(subject.onTintColor, theme.colors.ecosia.switchKnobActive.withAlphaComponent(0.4))
            XCTAssertEqual(subject.tintColor, theme.colors.ecosia.switchKnobDisabled)
        }
    }

    func testThemedSwitch_reThemedWhileOff_refreshesOffTint() {
        let subject = ThemedSwitch()
        subject.applyTheme(theme: EcosiaLightTheme())
        subject.isOn = false

        let darkTheme = EcosiaDarkTheme()
        subject.applyTheme(theme: darkTheme)

        XCTAssertEqual(subject.tintColor, darkTheme.colors.ecosia.switchKnobDisabled)
    }

    private func findSwitch(in cell: UICollectionViewListCell) -> UISwitch? {
        cell.frame = CGRect(x: 0, y: 0, width: 375, height: 44)
        cell.layoutIfNeeded()
        return cell.allSubviews.compactMap { $0 as? UISwitch }.first
    }
}

private extension UIView {
    var allSubviews: [UIView] { subviews + subviews.flatMap { $0.allSubviews } }
}
