---
id: UXXi1RHl2qYnvlfj9MCx
title: homepage.layout
folder: iOS / Homepage
tags: homepage, upgrade, chc, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `homepage.layout` in `firefox-ios/EcosiaUpgrade/test-plan/areas/homepage.md` (ecosia/ios-browser), merged with `NTPTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/NTP/`), part of the weekly iOS Critical Health Checks on BrowserStack. The homepage shows Ecosia's header, headline, climate counters, Customize button and search field, in portrait and landscape and in a new tab.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the homepage.
   Expected: From top to bottom: the header with the avatar (`user_avatar`) and the seed counter (`seed_count_view`), the headline, the climate counters reading "… trees planted by Ecosia" and "… funding climate projects", the Customize button, and the search field "Ask, search, browse…". The headline is fully visible in at most three lines; nothing overlaps and nothing sits behind the toolbar.
2. Goal: Check the homepage in landscape.
   Hint: Rotate the device to landscape, check, then rotate back to portrait.
   Expected: The same elements show; the headline takes at most two lines; nothing overlaps.
3. Goal: Open a new tab.
   Hint: Tap the toolbar's tabs button (`TabToolbar.tabsButton`), then the new tab button (`newTabButtonTabTray`).
   Expected: The new tab shows the same homepage, with its Customize button and counters.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
