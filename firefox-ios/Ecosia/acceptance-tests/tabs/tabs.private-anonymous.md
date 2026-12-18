---
id: HqhCHSFNvPSaEe0LHC5w
title: tabs.private-anonymous
folder: iOS / Tabs
tags: tabs, upgrade, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `tabs.private-anonymous` in `firefox-ios/EcosiaUpgrade/test-plan/areas/tabs.md` (ecosia/ios-browser). Private tabs leave no history and don't count searches. Verified by hand in feature test beac18085efd408d88c76ad8b4949522 (2026-12-07).

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close).

## Steps
1. Goal: Note the seed counter, then search "normal tab test" in the normal tab.
   Hint: `seed_count_view` in the homepage header. Search from the homepage search field (`NTPSearchBarTextField`). If the cookie consent sheet appears, tap "Reject non-essential".
   Expected: The seed counter shows 1; an Ecosia results page for "normal tab test" loads.
2. Goal: Open a private tab.
   Hint: Tab switcher (tab count button) → Private → new tab.
   Expected: The private homepage shows "Leave no traces on this device" on a dark background, with no Firefox wording.
3. Goal: In the private tab, search "secret", then open wikipedia.org from the address bar.
   Expected: Both load in the private tab.
4. Goal: Back in normal tabs, open History.
   Hint: Tab switcher → normal tabs → a normal tab; main menu (…) → History.
   Expected: History lists "normal tab test - Ecosia" and nothing from the private session: no "secret" search, no wikipedia.org.
5. Goal: Close History and read the seed counter on a normal tab's homepage.
   Expected: The seed counter still shows 1.

## Notes for automation
- Right after onboarding the counter can read "0 seeds" for a few seconds before it shows 1: wait for 1 (up to ~10 s) before taking the baseline.
- In private mode only the page content is dark; the status bar, address bar and toolbar stay light. That is the current production look, not a failure.

## Guardrails
- Cookie consent sheet: "Reject non-essential", never "Accept all".
- Never tap ads, "Sign in", or create an account.
