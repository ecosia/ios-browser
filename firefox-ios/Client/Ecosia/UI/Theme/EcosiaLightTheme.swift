// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import Ecosia

struct EcosiaLightTheme: Theme {
    public var type: ThemeType = .light
    public var colors: EcosiaThemeColourPalette = EcosiaLightColourPalette()
}

class EcosiaLightColourPalette: EcosiaThemeColourPalette {
    var ecosia: EcosiaSemanticColors {
        EcosiaLightSemanticColors()
    }

    var fallbackTheme: Theme {
        LightTheme()
    }

    // MARK: - Layers
    var layer1: UIColor { ecosia.backgroundPrimaryDecorative }
    var layer2: UIColor { ecosia.backgroundElevation1 }
    var layer3: UIColor { ecosia.backgroundPrimaryDecorative }
    var layer4: UIColor { fallbackTheme.colors.layer4 }
    var layer5: UIColor { ecosia.backgroundElevation1 }
    var layer5Hover: UIColor { ecosia.backgroundQuaternary }
    var layerScrim: UIColor { fallbackTheme.colors.layerScrim }
    var layerGradient: Gradient { fallbackTheme.colors.layerGradient }
    var layerGradientOverlay: Gradient { fallbackTheme.colors.layerGradientOverlay }
    var layerAccentNonOpaque: UIColor { ecosia.buttonBackgroundPrimary }
    var layerAccentPrivate: UIColor { ecosia.buttonContentSecondary }
    var layerAccentPrivateNonOpaque: UIColor { ecosia.textPrimary }
    var layerSepia: UIColor { fallbackTheme.colors.layerSepia }
    var layerHomepage: Gradient { fallbackTheme.colors.layerHomepage }
    var layerInformation: UIColor { fallbackTheme.colors.layerInformation }
    var layerSuccess: UIColor { fallbackTheme.colors.layerSuccess }
    var layerWarning: UIColor { ecosia.stateError }
    var layerCritical: UIColor { fallbackTheme.colors.layerCritical }
    var layerCriticalSubdued: UIColor { fallbackTheme.colors.layerCriticalSubdued }
    var layerSelectedText: UIColor { fallbackTheme.colors.layerSelectedText }
    var layerAutofillText: UIColor { fallbackTheme.colors.layerAutofillText }
    var layerEmphasis: UIColor { fallbackTheme.colors.layerEmphasis }
    var layerGradientURL: Gradient { fallbackTheme.colors.layerGradientURL }
    var layerSurfaceLow: UIColor { ecosia.backgroundPrimaryDecorative }
    var layerSurfaceMedium: UIColor { ecosia.backgroundElevation1 }
    var layerSurfaceMediumAlt: UIColor { fallbackTheme.colors.layerSurfaceMediumAlt }
    var layerSurfaceMediumAltGlass: UIColor { fallbackTheme.colors.layerSurfaceMediumAltGlass }
    var layerToolbarGlass: UIColor { fallbackTheme.colors.layerToolbarGlass }
    var layerSurfaceMediumAlpha: UIColor { fallbackTheme.colors.layerSurfaceMediumAlpha }
    var layerGradientSummary: Gradient { fallbackTheme.colors.layerGradientSummary }

    // MARK: - Actions
    var actionPrimary: UIColor { ecosia.buttonBackgroundPrimary }
    var actionPrimaryHover: UIColor { ecosia.buttonBackgroundPrimaryActive }
    var actionPrimaryDisabled: UIColor { fallbackTheme.colors.actionPrimaryDisabled }
    var actionSecondary: UIColor { ecosia.buttonBackgroundSecondary }
    var actionSecondaryDisabled: UIColor { fallbackTheme.colors.actionSecondaryDisabled }
    var actionSecondaryHover: UIColor { fallbackTheme.colors.actionSecondaryHover }
    var formSurfaceOff: UIColor { fallbackTheme.colors.formSurfaceOff }
    var formKnob: UIColor { fallbackTheme.colors.formKnob }
    var indicatorActive: UIColor { fallbackTheme.colors.indicatorActive }
    var indicatorInactive: UIColor { fallbackTheme.colors.indicatorInactive }
    var actionSuccess: UIColor { fallbackTheme.colors.actionSuccess }
    var actionWarning: UIColor { ecosia.stateError }
    var actionCritical: UIColor { fallbackTheme.colors.actionCritical }
    var actionInformation: UIColor { fallbackTheme.colors.actionInformation }
    var actionTabActive: UIColor { fallbackTheme.colors.actionTabActive }
    var actionTabInactive: UIColor { fallbackTheme.colors.actionTabInactive }
    var actionCloseButton: UIColor { fallbackTheme.colors.actionCloseButton }

    // MARK: - Text
    var textPrimary: UIColor { ecosia.textPrimary }
    var textSecondary: UIColor { ecosia.textSecondary }
    var textDisabled: UIColor { fallbackTheme.colors.textDisabled }
    var textCritical: UIColor { fallbackTheme.colors.textCritical }
    var textAccent: UIColor { ecosia.buttonBackgroundPrimary }
    var textOnDark: UIColor { fallbackTheme.colors.textOnDark }
    var textOnLight: UIColor { fallbackTheme.colors.textOnLight }
    var textInverted: UIColor { ecosia.textInversePrimary }
    var textInvertedDisabled: UIColor { fallbackTheme.colors.textInvertedDisabled }

    // MARK: - Icons
    var iconPrimary: UIColor { ecosia.buttonContentSecondary }
    var iconSecondary: UIColor { ecosia.buttonContentSecondary }
    var iconDisabled: UIColor { fallbackTheme.colors.iconDisabled }
    var iconAccent: UIColor { ecosia.iconDecorative }
    var iconOnColor: UIColor { fallbackTheme.colors.iconOnColor }
    var iconCritical: UIColor { ecosia.stateError }
    var iconSpinner: UIColor { fallbackTheme.colors.iconSpinner }
    var iconAccentViolet: UIColor { fallbackTheme.colors.iconAccentViolet }
    var iconAccentBlue: UIColor { fallbackTheme.colors.iconAccentBlue }
    var iconAccentPink: UIColor { fallbackTheme.colors.iconAccentPink }
    var iconAccentGreen: UIColor { fallbackTheme.colors.iconAccentGreen }
    var iconAccentYellow: UIColor { fallbackTheme.colors.iconAccentYellow }
    var iconRatingNeutral: UIColor { fallbackTheme.colors.iconRatingNeutral }

    // MARK: - Border
    var borderPrimary: UIColor { ecosia.borderDecorative }
    var borderSecondary: UIColor { fallbackTheme.colors.borderSecondary }
    var borderAccent: UIColor { actionPrimary }
    var borderAccentNonOpaque: UIColor { actionPrimary }
    var borderAccentPrivate: UIColor { actionPrimary }
    var borderInverted: UIColor { fallbackTheme.colors.borderInverted }
    var borderToolbarDivider: UIColor { fallbackTheme.colors.borderToolbarDivider }

    // MARK: - Shadow
    var shadowSubtle: UIColor { fallbackTheme.colors.shadowSubtle }
    var shadowDefault: UIColor { fallbackTheme.colors.shadowDefault }
    var shadowStrong: UIColor { fallbackTheme.colors.shadowStrong }
    var shadowBorder: UIColor { fallbackTheme.colors.shadowBorder }

    // MARK: - Gradient
    var gradientOnboardingStop1: UIColor { fallbackTheme.colors.gradientOnboardingStop1 }
    var gradientOnboardingStop2: UIColor { fallbackTheme.colors.gradientOnboardingStop2 }
    var gradientOnboardingStop3: UIColor { fallbackTheme.colors.gradientOnboardingStop3 }
    var gradientOnboardingStop4: UIColor { fallbackTheme.colors.gradientOnboardingStop4 }
    // The AI gradient of the page summary (loading screen, answer card and border, Firefox 161.0's restyle) in
    // Ecosia's colours instead of Firefox violet, pink and yellow (Dario, 2026-12-07, MOB-5371). Quick Answers, the
    // VPN sheet and Firefox's onboarding read it too, and none of them is shown.
    var gradientAIStrongStop1: UIColor { EcosiaColor.Green50 }
    var gradientAIStrongStop2: UIColor { ecosia.brandFeatured }
    var gradientAIStrongStop3: UIColor { ecosia.brandImpact }

    var faviconLetterColorSet: FaviconLetterColorSet { EcosiaFaviconColorSet() }

    // MARK: - Nova tokens
    // Ecosia: Nova is suppressed, so no Ecosia theme is ever a Nova theme and these tokens are never
    // rendered. They are required by ThemeColourPalette as of Firefox 155.1, so each one delegates to
    // the Firefox fallback theme rather than inventing an Ecosia brand value.
    var layerAccentSubtle: UIColor { fallbackTheme.colors.layerAccentSubtle }
    var layerInverse: UIColor { fallbackTheme.colors.layerInverse }
    var layerGlassTintNova: UIColor { fallbackTheme.colors.layerGlassTintNova }
    var layerGlassSelectedFill: UIColor { fallbackTheme.colors.layerGlassSelectedFill }
    var textToast: UIColor { fallbackTheme.colors.textToast }
    var iconInverted: UIColor { fallbackTheme.colors.iconInverted }
    var iconOnColorDisabled: UIColor { fallbackTheme.colors.iconOnColorDisabled }
    var iconPrivate: UIColor { fallbackTheme.colors.iconPrivate }
    var borderStrong: UIColor { fallbackTheme.colors.borderStrong }
    var borderAccentToast: UIColor { fallbackTheme.colors.borderAccentToast }
    var borderRadioButtonDefault: UIColor { fallbackTheme.colors.borderRadioButtonDefault }
    var gradient: Gradient { fallbackTheme.colors.gradient }
    var gradientAccent: Gradient { fallbackTheme.colors.gradientAccent }
    var gradientAccentSubtle: Gradient { fallbackTheme.colors.gradientAccentSubtle }
    var gradientAIStrong: Gradient {
        Gradient(colors: [gradientAIStrongStop1, gradientAIStrongStop2, gradientAIStrongStop3])
    }
    var gradientBorder: Gradient { fallbackTheme.colors.gradientBorder }
    var gradientPrivacy: Gradient { fallbackTheme.colors.gradientPrivacy }
    var gradientPrivacyMask: Gradient { fallbackTheme.colors.gradientPrivacyMask }
    var gradientWidgetSurface: Gradient { fallbackTheme.colors.gradientWidgetSurface }
    var gradientWidgetSurfaceStandard: Gradient { fallbackTheme.colors.gradientWidgetSurfaceStandard }
    var gradientWidgetSurfacePrivate: Gradient { fallbackTheme.colors.gradientWidgetSurfacePrivate }

    // MARK: - Tab Groups
    // Tab groups (Firefox 161.0) have no UI yet and their flag is off on every channel. Like the Nova tokens,
    // these delegate to the Firefox fallback theme until Ecosia decides on tab groups.
    var layerTabGroupGlassTint: UIColor { fallbackTheme.colors.layerTabGroupGlassTint }
    var gradientTabBorderYellow: Gradient { fallbackTheme.colors.gradientTabBorderYellow }
    var gradientTabBorderOrange: Gradient { fallbackTheme.colors.gradientTabBorderOrange }
    var gradientTabBorderRed: Gradient { fallbackTheme.colors.gradientTabBorderRed }
    var gradientTabBorderPink: Gradient { fallbackTheme.colors.gradientTabBorderPink }
    var gradientTabBorderPurple: Gradient { fallbackTheme.colors.gradientTabBorderPurple }
    var gradientTabBorderBlue: Gradient { fallbackTheme.colors.gradientTabBorderBlue }
    var gradientTabBorderCyan: Gradient { fallbackTheme.colors.gradientTabBorderCyan }
    var gradientTabBorderGreen: Gradient { fallbackTheme.colors.gradientTabBorderGreen }
    var gradientTabBorderGrey: Gradient { fallbackTheme.colors.gradientTabBorderGrey }
    var gradientTabBorderNoColor: Gradient { fallbackTheme.colors.gradientTabBorderNoColor }
    var tabGroupYellow: UIColor { fallbackTheme.colors.tabGroupYellow }
    var tabGroupOrange: UIColor { fallbackTheme.colors.tabGroupOrange }
    var tabGroupRed: UIColor { fallbackTheme.colors.tabGroupRed }
    var tabGroupPink: UIColor { fallbackTheme.colors.tabGroupPink }
    var tabGroupPurple: UIColor { fallbackTheme.colors.tabGroupPurple }
    var tabGroupBlue: UIColor { fallbackTheme.colors.tabGroupBlue }
    var tabGroupCyan: UIColor { fallbackTheme.colors.tabGroupCyan }
    var tabGroupGreen: UIColor { fallbackTheme.colors.tabGroupGreen }
    var tabGroupGrey: UIColor { fallbackTheme.colors.tabGroupGrey }
    var tabGroupNoColor: UIColor { fallbackTheme.colors.tabGroupNoColor }
}

private struct EcosiaLightSemanticColors: EcosiaSemanticColors {
    var backgroundNeutralInverse: UIColor = EcosiaColor.Gray80
    var backgroundNeutralTertiary: UIColor = EcosiaColor.Gray70
    var backgroundFeatured: UIColor = EcosiaColor.Grellow100
    var backgroundGradient: UIColor = EcosiaColor.White
    var backgroundPrimary: UIColor = EcosiaColor.White
    var backgroundPrimaryDecorative: UIColor = EcosiaColor.Gray10
    var backgroundRoleNegative: UIColor = EcosiaColor.Peach100
    var backgroundSecondary: UIColor = EcosiaColor.Gray10
    var backgroundTertiary: UIColor = EcosiaColor.Gray20
    var backgroundQuaternary: UIColor = EcosiaColor.Gray20
    var backgroundElevation1: UIColor = EcosiaColor.White
    var backgroundElevation2: UIColor = EcosiaColor.White
    var borderDecorative: UIColor = EcosiaColor.Gray30
    var borderNegative: UIColor = EcosiaColor.Claret300
    var formBorderPrimaryActive: UIColor = EcosiaColor.Gray70
    var brandFeatured: UIColor = EcosiaColor.Grellow100
    var brandImpact: UIColor = EcosiaColor.Yellow40
    var brandPrimary: UIColor = EcosiaColor.Gray70
    var buttonBackgroundFeatured: UIColor = EcosiaColor.Grellow100
    var buttonBackgroundFeaturedActive: UIColor = EcosiaColor.Grellow300
    var buttonBackgroundFeaturedHover: UIColor = EcosiaColor.Grellow200
    var buttonBackgroundPrimary: UIColor = EcosiaColor.Gray70
    var buttonBackgroundPrimaryActive: UIColor = EcosiaColor.Gray50
    var buttonBackgroundSecondary: UIColor = EcosiaColor.White
    var buttonBackgroundSecondaryActive: UIColor = EcosiaColor.Gray40
    var buttonBackgroundSecondaryHover: UIColor = EcosiaColor.Gray30
    var buttonBackgroundTransparentActive: UIColor = EcosiaColor.Gray30.withAlphaComponent(0.32)
    var buttonContentPrimary: UIColor = EcosiaColor.White
    var buttonContentSecondary: UIColor = EcosiaColor.Gray70
    var buttonContentSecondaryStatic: UIColor = EcosiaColor.Gray70
    var highlighter: UIColor = EcosiaColor.Grellow100.withAlphaComponent(0.32)
    var linkPrimary: UIColor = EcosiaColor.Gray70
    var iconDecorative: UIColor = EcosiaColor.Gray50
    var iconInverseStrong: UIColor = EcosiaColor.White
    var segmentedControlBackgroundActive: UIColor = EcosiaColor.Gray70
    var segmentedControlBackgroundRest: UIColor = EcosiaColor.Gray30
    var stateDisabled: UIColor = EcosiaColor.Gray30
    var stateError: UIColor = EcosiaColor.Red50
    var switchKnobActive: UIColor = EcosiaColor.Gray70
    var switchKnobDisabled: UIColor = EcosiaColor.Gray30
    var textPrimary: UIColor = EcosiaColor.Gray70
    var textInversePrimary: UIColor = EcosiaColor.White
    var textSecondary: UIColor = EcosiaColor.Gray50
    var textStaticDark: UIColor = EcosiaColor.Gray70
    var textStaticLight: UIColor = EcosiaColor.White
    // NTP glass tokens are "static" — same value in light and dark because they overlay a photo.
    var buttonBgGlassStatic: UIColor = EcosiaColor.Gray90.withAlphaComponent(0.32)
    var buttonBgGlassStaticActive: UIColor = EcosiaColor.Gray90.withAlphaComponent(0.64)
    var borderGlassStatic: UIColor = EcosiaColor.White.withAlphaComponent(0x3D / 255.0)
    var backgroundBalanceIncrement: UIColor = EcosiaColor.Peach100
    var textBalanceIncrement: UIColor = EcosiaColor.Peach700
}

/// Firefox's letter favicon colours, without the last one.
///
/// The letter image generator hashes a site into `backgroundColors.count` buckets. On main the hash skipped the
/// palette's last colour, so leaving it out keeps every site on the colour it has always had.
struct EcosiaFaviconColorSet: FaviconLetterColorSet {
    private let base: FaviconLetterColorSet = StandardFaviconColorSet()

    var backgroundColors: [UIColor] { Array(base.backgroundColors.dropLast()) }
    var letterColors: [UIColor] { Array(base.letterColors.dropLast()) }

    var iconAccentGreen1: UIColor { base.iconAccentGreen1 }
    var iconAccentGreen2: UIColor { base.iconAccentGreen2 }
    var iconAccentGreen3: UIColor { base.iconAccentGreen3 }
    var iconAccentGreen4: UIColor { base.iconAccentGreen4 }
    var iconAccentGreen5: UIColor { base.iconAccentGreen5 }
    var iconAccentGreen6: UIColor { base.iconAccentGreen6 }
    var iconAccentGreen7: UIColor { base.iconAccentGreen7 }

    var iconAccentRed1: UIColor { base.iconAccentRed1 }
    var iconAccentRed2: UIColor { base.iconAccentRed2 }
    var iconAccentRed3: UIColor { base.iconAccentRed3 }
    var iconAccentRed4: UIColor { base.iconAccentRed4 }
    var iconAccentRed5: UIColor { base.iconAccentRed5 }
    var iconAccentRed6: UIColor { base.iconAccentRed6 }
    var iconAccentRed7: UIColor { base.iconAccentRed7 }

    var iconAccentBlue1: UIColor { base.iconAccentBlue1 }
    var iconAccentBlue2: UIColor { base.iconAccentBlue2 }
    var iconAccentBlue3: UIColor { base.iconAccentBlue3 }
    var iconAccentBlue4: UIColor { base.iconAccentBlue4 }
    var iconAccentBlue5: UIColor { base.iconAccentBlue5 }
    var iconAccentBlue6: UIColor { base.iconAccentBlue6 }
    var iconAccentBlue7: UIColor { base.iconAccentBlue7 }

    var iconAccentCyan1: UIColor { base.iconAccentCyan1 }
    var iconAccentCyan2: UIColor { base.iconAccentCyan2 }
    var iconAccentCyan3: UIColor { base.iconAccentCyan3 }
    var iconAccentCyan4: UIColor { base.iconAccentCyan4 }
    var iconAccentCyan5: UIColor { base.iconAccentCyan5 }
    var iconAccentCyan6: UIColor { base.iconAccentCyan6 }
    var iconAccentCyan7: UIColor { base.iconAccentCyan7 }

    var iconAccentOrange1: UIColor { base.iconAccentOrange1 }
    var iconAccentOrange2: UIColor { base.iconAccentOrange2 }
    var iconAccentOrange3: UIColor { base.iconAccentOrange3 }
    var iconAccentOrange4: UIColor { base.iconAccentOrange4 }
    var iconAccentOrange5: UIColor { base.iconAccentOrange5 }
    var iconAccentOrange6: UIColor { base.iconAccentOrange6 }
    var iconAccentOrange7: UIColor { base.iconAccentOrange7 }

    var iconAccentPink1: UIColor { base.iconAccentPink1 }
    var iconAccentPink2: UIColor { base.iconAccentPink2 }
    var iconAccentPink3: UIColor { base.iconAccentPink3 }
    var iconAccentPink4: UIColor { base.iconAccentPink4 }
    var iconAccentPink5: UIColor { base.iconAccentPink5 }
    var iconAccentPink6: UIColor { base.iconAccentPink6 }
    var iconAccentPink7: UIColor { base.iconAccentPink7 }

    var iconAccentYellow1: UIColor { base.iconAccentYellow1 }
    var iconAccentYellow2: UIColor { base.iconAccentYellow2 }
    var iconAccentYellow3: UIColor { base.iconAccentYellow3 }
    var iconAccentYellow4: UIColor { base.iconAccentYellow4 }
    var iconAccentYellow5: UIColor { base.iconAccentYellow5 }
    var iconAccentYellow6: UIColor { base.iconAccentYellow6 }
    var iconAccentYellow7: UIColor { base.iconAccentYellow7 }
}
