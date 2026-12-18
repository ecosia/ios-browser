---
id: fB2hcQH8TIjFYtHfk4mf
title: target.ntp-search-bar-toolbar
folder: iOS / Target 162.0
tags: target, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.ntp-search-bar-toolbar` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 162.0 (FXIOS-17391, 17431; conflict #1, `BrowserViewController`). 162.0 removes `shouldHideAddressToolbar()`, which hid the address toolbar behind Ecosia's homepage search bar; MOB-5372 moves Ecosia's condition to `BrowserViewControllerLens`. The toolbar must hide and come back exactly as on main.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. On the homepage, screenshot: Ecosia's search bar shows, the address toolbar doesn't.
2. Open a website from a shortcut. Screenshot the address toolbar.
3. Leave the homepage by each route and screenshot the toolbar each time: open a new tab and go back with the back button; open the tab tray and pick a website tab; search from the homepage search bar.
4. On a loaded website, tap the address bar, then cancel. Screenshot.

## Expected
On the homepage only Ecosia's search bar; on every website the address toolbar is back; after cancelling, the page shows with no homepage overlay left on top (FXIOS-17431).

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
