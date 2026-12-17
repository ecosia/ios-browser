---
id: W7uFXBBR16kLRqDbWtUd
title: chc.history
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `HistoryTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/History/`), part of the weekly iOS Critical Health Checks on BrowserStack. History starts empty, lists visited pages newest first, can be searched and cleared, and stays cleared after a relaunch.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone, signed out.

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
2. Goal: Visit www.ecosia.org and find it in History.
   Hint: Type "www.ecosia.org/" in the homepage search field and tap Go. Go back to the homepage, then main menu → History.
   Expected: The page loads with the address bar showing "ecosia". History has a "Last Hour" section listing https://www.ecosia.org/ with its title.
3. Goal: Reopen the page from History.
   Hint: Tap the https://www.ecosia.org/ entry.
   Expected: ecosia.org loads again.
4. Goal: Visit the imprint and check the order.
   Hint: Open https://www.ecosia.org/imprint from the address bar. Then close all tabs from the tab tray ("Close All", and confirm). Open main menu → History.
   Expected: History lists https://www.ecosia.org/imprint first, above https://www.ecosia.org/, under "Last Hour".
5. Goal: Reopen the imprint from History.
   Hint: Tap the imprint entry, then close all tabs again.
   Expected: The imprint page loads and the address bar shows "ecosia.org/imprint".
6. Goal: Search History.
   Hint: Main menu → History, tap the search button and type "ecosia".
   Expected: The search field shows the hint "Enter search terms", and the results include https://www.ecosia.org/. Leave the search with Done, then close History with Done.
7. Goal: Clear all History.
   Hint: Main menu → History, tap the delete button and choose "All Time".
   Expected: Before deleting, History lists both pages. The delete options are "Last Hour", "Last 24 Hours", "Last 7 Days", "Last 4 Weeks", "All Time" and "Cancel" (where iOS 26 shows the options as a pop-up without a Cancel button, tapping outside the pop-up counts as Cancel; a bottom sheet must still have a real Cancel button). Afterwards History shows its empty state as in step 1. Close with Done.
8. Goal: Check that History stays empty after a relaunch.
   Hint: Kill the app, launch it again, then main menu → History.
   Expected: History shows its empty state.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never sign in.
