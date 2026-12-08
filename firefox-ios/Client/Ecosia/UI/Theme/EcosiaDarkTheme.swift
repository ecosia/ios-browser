// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import Ecosia

public struct EcosiaDarkTheme: Theme {
    public var type: ThemeType = .dark
    public var colors: EcosiaThemeColourPalette = EcosiaDarkColourPalette()
}

private class EcosiaDarkColourPalette: EcosiaLightColourPalette {
    override var ecosia: EcosiaSemanticColors {
        EcosiaDarkSemanticColors()
    }

    override var fallbackTheme: Theme {
        DarkTheme()
    }

    // The AI gradient's green, lighter so it stands out on dark backgrounds (see EcosiaLightColourPalette).
    override var gradientAIStrongStop1: UIColor { EcosiaColor.Green30 }
}

private struct EcosiaDarkSemanticColors: EcosiaSemanticColors {
    var backgroundNeutralInverse: UIColor = EcosiaColor.White
    var backgroundNeutralTertiary: UIColor = EcosiaColor.Gray80
    var backgroundFeatured: UIColor = EcosiaColor.Grellow700
    var backgroundGradient: UIColor = EcosiaColor.Gray90
    var backgroundPrimary: UIColor = EcosiaColor.Gray90
    var backgroundPrimaryDecorative: UIColor = EcosiaColor.Gray90
    var backgroundRoleNegative: UIColor = EcosiaColor.Claret800
    var backgroundSecondary: UIColor = EcosiaColor.Gray80
    var backgroundTertiary: UIColor = EcosiaColor.Gray70
    var backgroundQuaternary: UIColor = EcosiaColor.Gray70
    var backgroundElevation1: UIColor = EcosiaColor.Gray80
    var backgroundElevation2: UIColor = EcosiaColor.Gray70
    var borderDecorative: UIColor = EcosiaColor.Gray60
    var borderNegative: UIColor = EcosiaColor.Claret600
    var formBorderPrimaryActive: UIColor = EcosiaColor.White
    var brandFeatured: UIColor = EcosiaColor.Grellow100
    var brandImpact: UIColor = EcosiaColor.Yellow40
    var brandPrimary: UIColor = EcosiaColor.White
    var buttonBackgroundFeatured: UIColor = EcosiaColor.Grellow100
    var buttonBackgroundFeaturedActive: UIColor = EcosiaColor.Grellow300
    var buttonBackgroundFeaturedHover: UIColor = EcosiaColor.Grellow200
    var buttonBackgroundPrimary: UIColor = EcosiaColor.White
    var buttonBackgroundPrimaryActive: UIColor = EcosiaColor.Gray40
    var buttonBackgroundSecondary: UIColor = EcosiaColor.Gray90
    var buttonBackgroundSecondaryActive: UIColor = EcosiaColor.Gray50
    var buttonBackgroundSecondaryHover: UIColor = EcosiaColor.Gray70
    var buttonBackgroundTransparentActive: UIColor = EcosiaColor.Gray70.withAlphaComponent(0.24)
    var buttonContentPrimary: UIColor = EcosiaColor.White
    var buttonContentSecondary: UIColor = EcosiaColor.White
    var buttonContentSecondaryStatic: UIColor = EcosiaColor.Gray70
    var highlighter: UIColor = EcosiaColor.Grellow100.withAlphaComponent(0.32)
    var linkPrimary: UIColor = EcosiaColor.White
    var iconDecorative: UIColor = EcosiaColor.White
    var iconInverseStrong: UIColor = EcosiaColor.Black
    var segmentedControlBackgroundActive: UIColor = EcosiaColor.Gray60
    var segmentedControlBackgroundRest: UIColor = EcosiaColor.Gray80
    var stateDisabled: UIColor = EcosiaColor.Gray50
    var stateError: UIColor = EcosiaColor.Red30
    var switchKnobActive: UIColor = EcosiaColor.Gray70
    var switchKnobDisabled: UIColor = EcosiaColor.White
    var textPrimary: UIColor = EcosiaColor.White
    var textInversePrimary: UIColor = EcosiaColor.Gray90
    var textSecondary: UIColor = EcosiaColor.Gray30
    var textStaticDark: UIColor = EcosiaColor.Gray70
    var textStaticLight: UIColor = EcosiaColor.White
    // NTP glass tokens are "static" — same value in light and dark because they overlay a photo.
    var buttonBgGlassStatic: UIColor = EcosiaColor.Gray90.withAlphaComponent(0.32)
    var buttonBgGlassStaticActive: UIColor = EcosiaColor.Gray90.withAlphaComponent(0.64)
    var borderGlassStatic: UIColor = EcosiaColor.White.withAlphaComponent(0x3D / 255.0)
    var backgroundBalanceIncrement: UIColor = EcosiaColor.Peach100
    var textBalanceIncrement: UIColor = EcosiaColor.Peach700
}
