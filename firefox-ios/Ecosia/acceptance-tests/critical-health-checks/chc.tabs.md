---
id: nixR7c0QNV5BT2h5B8Dr
title: chc.tabs
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `TabsTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Tabs/`), part of the weekly iOS Critical Health Checks on BrowserStack. The tab tray, opening a tab, closing and undoing, switching tabs, and swiping a tab away.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone, signed out.

The article used below: https://blog.ecosia.org/ecosia-financial-reports-tree-planting-receipts/, titled "Ecosia's financial reports".

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the tab tray.
   Hint: Tap the toolbar's tabs button (`TabToolbar.tabsButton`).
   Expected: The tab tray opens with "Tabs", "Private", Close All (`closeAllTabsButtonTabTray`) and the new tab button (`newTabButtonTabTray`). Close it with Done (`doneButtonTabTray`).
2. Goal: Open the article in a new tab.
   Hint: In the tab tray, tap the new tab button. Type the article's address in the search field and tap Go.
   Expected: The new tab shows the homepage first. The article loads, and the address bar shows blog.ecosia.org and "tree-planting-receipts".
3. Goal: Check both tabs in the tray.
   Hint: Open the tab tray.
   Expected: It shows two tabs, each with a close button: "Ecosia's financial reports" and "Homepage". Close the tray with Done.
4. Goal: Close a tab and undo it.
   Hint: Go back to the homepage if a page is open. Open the tab tray and tap the first tab's close button. If an "Undo" toast appears, tap it.
   Expected: The tray shows one tab after closing. If you tapped Undo, it shows two again.
5. Goal: Close tabs until one is left.
   Hint: Close the first tab again.
   Expected: The app shows the homepage, and the toolbar's tab counter shows 1.
6. Goal: Switch tabs.
   Hint: Open a new tab from the tray, open the article in it, then open the tray and tap the "Homepage" tab.
   Expected: The app switches to the homepage tab and shows "Ask, search, browse…".
7. Goal: Swipe a tab away.
   Hint: Open a new tab from the tray and open the article in it. Open the tray and swipe the currently selected tab to the left.
   Expected: Before swiping the tray shows 3 tabs; afterwards 2.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never sign in. Stay out of private tabs.
