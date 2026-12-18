---
id: G9oS6KSggbGyZNQiGoDx
title: toolbar.position
folder: iOS / Toolbar
tags: toolbar, upgrade, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `toolbar.position` in `firefox-ios/EcosiaUpgrade/test-plan/areas/toolbar.md` (ecosia/ios-browser). Address bar position: at the bottom by default, at the top once chosen, and it stays after a relaunch. Verified by hand in feature test 2469528d793944cfb738eab590a4ecc7 (2026-12-07).

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close).

## Steps
1. Goal: Open a website and check where the address bar is.
   Hint: From the homepage search field (`NTPSearchBarTextField`) search "trees"; on the results page find the address bar (`AddressToolbar.address`).
   Expected: The address bar is at the bottom of the screen, just above the toolbar (Back, Forward, New Tab, Tabs, Menu).
2. Goal: Choose Top in Settings.
   Hint: Main menu (… in the toolbar) → Settings → Customization → Address Bar → "Top". Go back and tap Done.
   Expected: On the results page the address bar is now at the top of the screen; the toolbar stays at the bottom; every button keeps its icon.
3. Goal: Relaunch the app.
   Hint: The app saves the open tabs asynchronously: after the page has loaded, wait a little before terminating. Then terminate the app and launch it again (data kept).
   Expected: The restored page still shows the address bar at the top, and Settings → Address Bar still has Top selected.

## Notes for automation
- Judge the position on a page, never on the homepage: the homepage hides the address bar and shows Ecosia's own search field (`NTPSearchBarTextField`), which stays at the bottom in both positions by design.
- Known production bug, not part of this test's verdict: with Top chosen, the homepage shows an empty pale band behind the status bar.

## Guardrails
- Cookie consent sheet: "Reject non-essential", never "Accept all".
- Never tap ads, "Sign in", or create an account.
