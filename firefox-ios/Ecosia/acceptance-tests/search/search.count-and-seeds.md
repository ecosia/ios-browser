---
id: Q5CdQyQG0Rir5ZuX3uEQ
title: search.count-and-seeds
folder: iOS / Search
tags: search, upgrade, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.count-and-seeds` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser). Signed out, the seed counter in the homepage header collects one seed per day, not per search. Verified by hand in feature test dad46e79554c4e7d93c17a9a77c1f2ce (2026-12-07).

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close).

## Steps
1. Goal: Read the seed counter on the homepage.
   Hint: `seed_count_view` in the header, top right (accessibility value like "1 seeds").
   Expected: The seed counter shows 1.
2. Goal: Search "plant trees", "forest" and "climate" one after another.
   Hint: First search from the homepage search field (`NTPSearchBarTextField`), the next two from the address bar (`AddressToolbar.address`). If the cookie consent sheet appears, tap "Reject non-essential".
   Expected: Each loads an Ecosia results page with the query in the address bar.
3. Goal: Open a new tab so the homepage shows.
   Expected: The seed counter on the homepage still shows 1.

## Notes for automation
- Right after onboarding the counter can read "0 seeds" for a few seconds before it shows 1: wait for 1 (up to ~10 s) rather than reading it once.
- Results pages are web content; assert on the address bar's query, not on result titles.

## Guardrails
- Cookie consent sheet: "Reject non-essential", never "Accept all".
- Never tap ads, "Sign in", or create an account.
