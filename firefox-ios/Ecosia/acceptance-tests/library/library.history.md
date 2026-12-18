---
id: uqN5LRLKDhdcx1kFNkSo
title: library.history
folder: iOS / Library
tags: library, upgrade, chc, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `library.history` in `firefox-ios/EcosiaUpgrade/test-plan/areas/library.md` (ecosia/ios-browser), merged with `HistoryTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/History/`), part of the weekly iOS Critical Health Checks on BrowserStack. History starts empty, lists visited pages newest first, reopens them, can be searched, and entries can be deleted one by one or all at once; it stays empty after a relaunch.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check that History is empty.
   Hint: Open the main menu (`TabToolbar.menuButton`) and tap History (`MainMenu.History`).
   Expected: The library opens on History, titled "History", with Done and the Bookmarks, History, Downloads and Reading List tabs. It shows "Recently closed" (`HistoryPanel.recentlyClosedCell`), text saying websites you've visited recently will show up here, plus the search (`historyBottomSearchButton`) and delete (`historyBottomDeleteButton`) buttons. Close with Done.
2. Goal: Visit wikipedia.org, then example.com, then wikimedia.org in the same tab, then open History.
   Hint: Type each into the address bar and submit; wait for each to load (retry once with "Try again" on a network error). Then main menu → History.
   Expected: History lists wikimedia.org, example.com and wikipedia.org in that order (newest first) under a time heading such as "Last Hour".
3. Goal: Reopen example.com from History.
   Hint: Tap its entry.
   Expected: example.com loads and the address bar shows "example.com".
4. Goal: Search History for "wiki".
   Hint: Main menu → History, tap the search button. When done, clear the text with the x button (not Cancel) so the full list returns, then leave the search.
   Expected: The search field shows the hint "Enter search terms". Only the wikipedia.org and wikimedia.org entries are listed; example.com is not.
5. Goal: Delete the example.com entry.
   Hint: Swipe left on it and tap Delete.
   Expected: example.com is gone; the other entries remain.
6. Goal: Clear all History.
   Hint: Tap the delete button and choose "All Time".
   Expected: The delete options are "Last Hour", "Last 24 Hours", "Last 7 Days", "Last 4 Weeks", "All Time" and "Cancel" (where iOS 26 shows the options as a pop-up without a Cancel button, tapping outside the pop-up counts as Cancel; a bottom sheet must still have a real Cancel button). Afterwards History shows its empty state as in step 1. Close with Done.
7. Goal: Check that History stays empty after a relaunch.
   Hint: Kill the app, launch it again, then main menu → History.
   Expected: History shows its empty state.

## Notes for automation
- Avoid britannica.com: its Cloudflare check adds a second history row.
- Known production bug, not part of this test's verdict: Cancel on the History search leaves the list filtered; clear the text with x instead.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
