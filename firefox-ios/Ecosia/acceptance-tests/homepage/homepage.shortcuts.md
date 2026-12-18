---
id: hXi23OY3WWeql3ag3jVj
title: homepage.shortcuts
folder: iOS / Homepage
tags: homepage, upgrade, chc
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `homepage.shortcuts` in `firefox-ios/EcosiaUpgrade/test-plan/areas/homepage.md` (ecosia/ios-browser), merged with `NTPTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/NTP/`), part of the weekly iOS Critical Health Checks on BrowserStack. Visited sites become shortcuts (top sites) on the homepage, open their site, and can be removed.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Visit wikipedia.org, example.com and wikimedia.org so they become shortcuts.
   Hint: From the homepage search field type each address and tap Go, wait for the page, then open a new tab from the tab tray.
   Expected: The new tab's homepage shows the visited sites as shortcuts with their site icons, Wikipedia among them.
2. Goal: Open Wikipedia from its shortcut.
   Hint: Tap the Wikipedia shortcut, wait for the page, then tap Back.
   Expected: wikipedia.org loads and the address bar shows "wikipedia.org". Back on the homepage, the Wikipedia shortcut is still there.
3. Goal: Remove a shortcut.
   Hint: Long-press the example.com shortcut and choose Remove.
   Expected: The example.com shortcut disappears.
4. Goal: Check it stays removed.
   Hint: Open a new tab from the tab tray.
   Expected: The homepage shows the other shortcuts but not example.com.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
