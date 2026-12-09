---
id: uqN5LRLKDhdcx1kFNkSo
title: library.history
folder: Upgrade test plan / Library
tags: upgrade-plan, library, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `library.history` in `firefox-ios/EcosiaUpgrade/test-plan/areas/library.md` (ecosia/ios-browser). History lists visited pages newest first, can be searched, and entries can be deleted one by one or cleared. Verified by hand in feature test 8b855c1f07774a61b4532026c1194e97 (2026-12-07).

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English device, signed out.

## Start state
Fresh install.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close).

## Steps
1. Goal: Visit wikipedia.org, then example.com, then wikimedia.org in the same tab, then open History.
   Hint: Type each into the address bar and submit; wait for each to load (retry once with "Try again" on a network error). Then main menu (…) → History.
   Expected: History lists wikimedia.org, example.com and wikipedia.org in that order (newest first) under a time heading such as "Last Hour".
2. Goal: Search History for "wiki".
   Hint: The search button is at the bottom of the History screen. When done, clear the text with the x button (not Cancel) so the full list returns.
   Expected: Only the wikipedia.org and wikimedia.org entries are listed; example.com is not.
3. Goal: Delete the example.com entry.
   Hint: Swipe left on it and tap Delete.
   Expected: example.com is gone; the other entries remain.
4. Goal: Clear recent history.
   Hint: Trash button at the bottom left → "Last Hour" (it clears at once, without a second confirmation).
   Expected: History shows its empty state ("Websites you’ve visited recently will show up here.").

## Notes for automation
- Avoid britannica.com: its Cloudflare check adds a second history row.
- Known production bug, not part of this test's verdict: Cancel on the History search leaves the list filtered; clear the text with x instead.

## Guardrails
- Never tap ads, "Sign in", or create an account. Dismiss sites' cookie banners with their reject option.
