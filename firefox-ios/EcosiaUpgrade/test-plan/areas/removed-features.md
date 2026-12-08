# Removed Firefox features

Firefox features Ecosia turns off must have no entry point anywhere in the app (diary 162.md, "Product decisions now in force"; inventory 160.1 for the wallpaper sheet and the reinstall check; inventory 162.0 for Fox Dash and the Terms of Use sheet).

Covers:
- `firefox-ios/Client/FeatureFlags/`
- `firefox-ios/nimbus-features/`
- `firefox-ios/Client/Frontend/Browser/MainMenu/MainMenuConfigurationUtility.swift`

```mermaid
flowchart LR
  removed[Removed features]
  removed --> removed-features.no-entry-points
  removed --> removed-features.lens-off
  removed --> removed-features.quick-answers-off
  removed --> removed-features.vpn-off
  removed --> removed-features.ad-blocker-off
  removed --> removed-features.nova-off
  removed --> removed-features.report-broken-site-off
  removed --> removed-features.privacy-dashboard-off
  removed --> removed-features.multi-day-onboarding-off
  removed --> removed-features.search-config-v3-off
  removed --> removed-features.reinstall-check-off
  removed --> removed-features.wallpaper-sheet-off
  removed --> removed-features.fox-dash-off
  removed --> removed-features.terms-of-use-off
```

## removed-features.no-entry-points
p1 · automated: RemovedFeaturesUITests/testNoEntryPoints

No visible entry point for Google Lens, Quick Answers (voice), VPN, the ad blocker or Firefox's wallpaper engagement sheet.

**Setup:** fresh install · en

1. CI visits the homepage, the focused address bar, a local page, its main menu with "More" expanded, and every settings row.
2. It opens five new tabs in a row (the wallpaper sheet would appear on the homepage).

**Expect:** the test passes: none of the features' identifiers, and no "Lens", "VPN" or "Quick Answers" label, appear on any of these screens. The ads on Ecosia's results are `removed-features.ad-blocker-off`'s check.

## removed-features.lens-off
p1 · automated: FeatureConfigurationTests/testGoogleLensIsOff

Google Lens is off on every channel.

**Setup:** existing · en

1. CI runs the test.

**Expect:** it passes.

## removed-features.quick-answers-off
p1 · automated: FeatureConfigurationTests/testQuickAnswersAreOff

Quick Answers is off on every channel, including 160.1's follow-up questions and opt-in redesign.

**Setup:** existing · en

1. CI runs the test.

**Expect:** it passes.

## removed-features.vpn-off
p1 · automated: FeatureConfigurationTests/testVPNIsOff

The VPN promotion, settings row and error page are off, and 162.0's onboarding sheet and leak-guard toast with them (on in Firefox's beta since 162.0).

**Setup:** existing · en

1. CI runs the test.

**Expect:** it passes.

## removed-features.ad-blocker-off
p1 · automated: FeatureConfigurationTests/testAdBlockerAndItsBadgeAreOff

The ad blocker and its badge are off, so Ecosia's ads stay visible.

**Setup:** existing · en

1. CI runs the test.

**Expect:** it passes.

## removed-features.nova-off
p2 · automated: FeatureConfigurationTests/testNovaDesignIsOff

Firefox's Nova redesign stays off.

**Setup:** existing · en

1. CI runs the test.

**Expect:** it passes.

## removed-features.report-broken-site-off
p2 · automated: FeatureConfigurationTests/testReportBrokenSiteIsOff

Firefox's Report Broken Site is off on every channel.

**Setup:** existing · en

1. CI runs the test; `check-feature-config.sh` checks beta and release.

**Expect:** it passes.

## removed-features.privacy-dashboard-off
p2 · automated: FeatureConfigurationTests/testPrivacyDashboardIsOff

Firefox's homepage privacy dashboard is off on every channel.

**Setup:** existing · en

1. CI runs the test; `check-feature-config.sh` checks beta and release.

**Expect:** it passes.

## removed-features.multi-day-onboarding-off
p2 · automated: FeatureConfigurationTests/testMultiDayOnboardingIsOff

Firefox's multi-day onboarding is off on every channel.

**Setup:** existing · en

1. CI runs the test; `check-feature-config.sh` checks beta and release.

**Expect:** it passes.

## removed-features.search-config-v3-off
p1 · automated: FeatureConfigurationTests/testSearchConfigV3IsOff

Search config v3 is off, so only Ecosia's code chooses the default engine (inventory 160.1).

**Setup:** existing · en

1. CI runs the test; `check-feature-config.sh` checks beta and release.

**Expect:** it passes.

## removed-features.reinstall-check-off
p2 · automated: FeatureConfigurationTests/testCheckForReinstallsIsOff

Firefox's reinstall check (160.1) is off: no install telemetry to Mozilla. Firefox turned it on for every channel in 162.0.

**Setup:** existing · en

1. CI runs the test; `check-feature-config.sh` checks beta and release.

**Expect:** it passes.

## removed-features.wallpaper-sheet-off
p2 · automated: FeatureConfigurationTests/testWallpaperEngagementSheetIsOff

Firefox's wallpaper engagement sheet (160.1) is off.

**Setup:** existing · en

1. CI runs the test; `check-feature-config.sh` checks beta and release.

**Expect:** it passes.

## removed-features.fox-dash-off
p2 · origin inventory 162.0 (FXIOS-17395)

Firefox's Fox Dash game (162.0, on in Firefox's developer channel) has no entry point. An agent flow until MOB-5372 locks the flag with a `FeatureConfigurationTests` test; then it becomes `automated:`.

**Setup:** fresh install · en

1. On the homepage, long-press the Ecosia logo in the header for two seconds. Screenshot.

**Expect:** no game opens; the homepage is unchanged.

## removed-features.terms-of-use-off
p1 · origin inventory 162.0 (FXIOS-17345, 17252)

Mozilla's Terms of Use sheet (on in Firefox's developer channel since 161.1) never shows. An agent flow until MOB-5372 locks the flag with a `FeatureConfigurationTests` test; then it becomes `automated:`.

**Setup:** fresh install · en

1. Complete onboarding. Screenshot the homepage.
2. Send the app to the background, open it again after 10 seconds. Screenshot.

**Expect:** no Terms of Use sheet or Mozilla terms link at either point.
