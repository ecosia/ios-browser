// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import XCTest
@testable import Client

/// MOB-5397: letter favicons keep main's colours, where the hash spread sites over 41 buckets, not 42.
final class EcosiaFaviconColorSetTests: XCTestCase {
    private let mainBackgroundHexes = [
        0x2e761a, 0x399320, 0x40a624, 0x57bd35, 0x70cf5b, 0x90e07f, 0xb1eea5,
        0x881606, 0xaa1b08, 0xc21f09, 0xd92215, 0xee4b36, 0xf67964, 0xffa792,
        0x025295, 0x0568ba, 0x0675d3, 0x0996f8, 0x2ea3ff, 0x61b4ff, 0x95cdff,
        0x00736f, 0x01908b, 0x01a39d, 0x01bdad, 0x27d9d2, 0x58e7e6, 0x89f4f5,
        0xc84510, 0xe35b0f, 0xf77100, 0xff9216, 0xffad2e, 0xffc446, 0xffdf81,
        0x911a2e, 0xb7223b, 0xcf2743, 0xea385e, 0xfa526e, 0xff7a8d
    ]

    func testBackgroundColors_matchMainBuckets() {
        let subject = EcosiaFaviconColorSet()

        XCTAssertEqual(subject.backgroundColors.map(hex), mainBackgroundHexes)
    }

    func testLetterColors_areWhiteForEveryBucket() {
        let subject = EcosiaFaviconColorSet()

        XCTAssertEqual(subject.letterColors, Array(repeating: .white, count: mainBackgroundHexes.count))
    }

    func testEcosiaThemes_useEcosiaColorSet() {
        let themes: [Theme] = [EcosiaLightTheme(), EcosiaDarkTheme()]

        for theme in themes {
            XCTAssertEqual(theme.colors.faviconLetterColorSet.backgroundColors.map(hex), mainBackgroundHexes)
        }
    }

    @MainActor
    func testWindowNonspecificTheme_usesEcosiaColorSet() {
        for themeType in [ThemeType.light, .dark] {
            let userDefaults = MockUserDefaults()
            userDefaults.set(themeType.rawValue, forKey: EcosiaThemeManager.ThemeKeys.themeName)
            let subject = EcosiaThemeManager(userDefaults: userDefaults, sharedContainerIdentifier: "test")

            let colorSet = subject.windowNonspecificTheme().colors.faviconLetterColorSet

            XCTAssertEqual(colorSet.backgroundColors.map(hex), mainBackgroundHexes)
        }
    }

    private func hex(_ color: UIColor) -> Int {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return (Int((red * 255).rounded()) << 16) | (Int((green * 255).rounded()) << 8) | Int((blue * 255).rounded())
    }
}
