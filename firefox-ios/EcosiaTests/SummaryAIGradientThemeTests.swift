// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import XCTest
@testable import Client

/// Firefox 161.0 restyled the page summary with an "AI gradient" (loading screen, answer card and border).
/// Ecosia keeps the layout in its own colours, not Firefox violet (Dario, 2026-12-07, MOB-5371).
final class SummaryAIGradientThemeTests: XCTestCase {

    func testLightThemeUsesEcosiaColours() {
        let colors = EcosiaLightTheme().colors

        XCTAssertEqual(colors.gradientAIStrongStop1, EcosiaColor.Green50)
        XCTAssertEqual(colors.gradientAIStrongStop2, EcosiaColor.Grellow100)
        XCTAssertEqual(colors.gradientAIStrongStop3, EcosiaColor.Yellow40)
        XCTAssertEqual(colors.gradientAIStrong.colors,
                       [EcosiaColor.Green50, EcosiaColor.Grellow100, EcosiaColor.Yellow40])
    }

    func testDarkThemeUsesEcosiaColours() {
        let colors = EcosiaDarkTheme().colors

        XCTAssertEqual(colors.gradientAIStrongStop1, EcosiaColor.Green30)
        XCTAssertEqual(colors.gradientAIStrongStop2, EcosiaColor.Grellow100)
        XCTAssertEqual(colors.gradientAIStrongStop3, EcosiaColor.Yellow40)
        XCTAssertEqual(colors.gradientAIStrong.colors,
                       [EcosiaColor.Green30, EcosiaColor.Grellow100, EcosiaColor.Yellow40])
    }

    func testNoThemeUsesFirefoxColours() {
        let firefoxThemes: [Theme] = [LightTheme(), DarkTheme()]
        let firefoxStops: [UIColor] = firefoxThemes.flatMap(aiStops)
        let ecosiaThemes: [Theme] = [EcosiaLightTheme(), EcosiaDarkTheme()]

        for theme in ecosiaThemes {
            let stops: [UIColor] = aiStops(of: theme)
            XCTAssertTrue(stops.allSatisfy { !firefoxStops.contains($0) }, "\(theme.type) still uses Firefox's AI colours")
        }
    }

    /// The summary's loading screen shows this asset from the app bundle instead of Firefox's fox (MOB-5372).
    func testLoadingLogoIsInTheAppBundle() {
        XCTAssertNotNil(UIImage(named: "ecosiaHomeHeaderLogoBall"))
    }

    private func aiStops(of theme: Theme) -> [UIColor] {
        let colors = theme.colors
        return [colors.gradientAIStrongStop1, colors.gradientAIStrongStop2, colors.gradientAIStrongStop3]
    }
}
