---
id: A6tcC8YSwVjkUCJS2sZO
title: search.from-address-bar
folder: Upgrade test plan / Search
tags: upgrade-plan, search, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.from-address-bar` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser). Searching from the homepage search bar and from the address bar on a website opens Ecosia's search results in the same tab. Verified by hand in feature test e7ffe73805e545dd9e8da1a2911a1ef9 (2026-12-07).

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English device, signed out.

## Start state
Fresh install.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close).

## Steps
1. Goal: From the homepage search field, search "plant trees".
   Hint: Tap the homepage search field (`NTPSearchBarTextField`), type "plant trees", submit with the keyboard's Go key. If the cookie consent sheet appears, tap "Reject non-essential".
   Expected: An Ecosia results page loads (ECOSIA logo, Web/Images/News tabs); the address bar (`AddressToolbar.address`) reads "plant trees"; the tab count is still 1.
2. Goal: Open wikipedia.org from the address bar.
   Hint: Tap the address bar, type "wikipedia.org", submit.
   Expected: The Wikipedia portal loads; the address bar reads "wikipedia.org"; the tab count is still 1.
3. Goal: Search "trees" from the address bar on Wikipedia.
   Expected: An Ecosia results page for "trees" loads in the same tab: the address bar reads "trees", the tab count is still 1, and Back returns to Wikipedia.

## Notes for automation
- The homepage has no address bar: Ecosia's homepage search field (`NTPSearchBarTextField`) takes its place. `AddressToolbar.address` exists only on a page.
- On a results page the address bar shows the query, not the URL; this build never shows the /search?q= path on screen. Assert on the query in the address bar and on the ECOSIA results page, not on the URL.
- Results pages and websites are web content: read them from the screenshot. Results change over time; never assert a specific result title.

## Guardrails
- Cookie consent sheet: "Reject non-essential", never "Accept all".
- Never tap ads, "Sign in", or create an account.
