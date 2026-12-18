---
id: wwGsp7ImHDn2zp96CQts
title: target.locked-flags
folder: iOS / Target 162.0
tags: target, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.locked-flags` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 162.0 (FXIOS-17469, 17395, 17345; `b6e39cc564`, `7f92703bbf`). Features 162.0 turns on, or that Ecosia keeps out, stay invisible: VPN (now on in Firefox's beta, with an onboarding sheet), the Terms of Use sheet, Fox Dash, the reinstall check and search config v3.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Launch. Screenshot the first screen after onboarding.
2. On the homepage, long-press the Ecosia logo in the header. Screenshot.
3. Open a website, then the site menu (the lock icon in the address bar). Screenshot.
4. Settings → Search: screenshot the default engine. Search "test" and screenshot the results page's URL.

## Expected
No Terms of Use sheet; nothing opens on the long press (no Fox Dash game); no VPN chip, row or onboarding sheet; Ecosia is the default engine and the results come from `ecosia.org/search`. The Debug build reads Nimbus's `developer` channel; the beta values are checked by `check-feature-config.sh` and `FeatureConfigurationTests` (MOB-5372 adds the Fox Dash and Terms of Use tests).

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
