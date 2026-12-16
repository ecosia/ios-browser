---
id: UXXi1RHl2qYnvlfj9MCx
title: chc.new-tab-page
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `NTPTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/NTP/`), part of the weekly iOS Critical Health Checks on BrowserStack. The homepage shows the climate counters and the main menu, a visited site becomes a top site, and a new tab opens the homepage.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone, signed out.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the homepage.
   Expected: The Customize button shows, and the climate counters read "… trees planted by Ecosia" and "… funding climate projects".
2. Goal: Check the main menu.
   Hint: Open the main menu (`TabToolbar.menuButton`).
   Expected: It lists Bookmarks, History, Downloads, Passwords, Help, Report an issue and Settings (`MainMenu.Bookmarks`, `MainMenu.History`, `MainMenu.Downloads`, `MainMenu.Passwords`, `MainMenu.Help`, `MainMenu.ReportIssue`, `MainMenu.Settings`). Close the menu.
3. Goal: Visit Wikipedia so it becomes a top site.
   Hint: Tap the homepage search field, type "wikipedia.org", tap the keyboard's Go key, wait for the page, then tap the toolbar's Back button.
   Expected: Back on the homepage, the first top site is "Wikipedia".
4. Goal: Open Wikipedia from its top site.
   Hint: Tap the first top site, wait for the page, then tap Back.
   Expected: wikipedia.org loads and the address bar shows "wikipedia.org". Back on the homepage, the first top site is still "Wikipedia".
5. Goal: Open a new tab.
   Hint: Tap the toolbar's tabs button (`TabToolbar.tabsButton`), then the new tab button (`newTabButtonTabTray`).
   Expected: The new tab shows the homepage with its Customize button.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never sign in.
