---
id: nixR7c0QNV5BT2h5B8Dr
title: tabs.tray
folder: iOS / Tabs
tags: tabs, upgrade, chc, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `tabs.tray` in `firefox-ios/EcosiaUpgrade/test-plan/areas/tabs.md` (ecosia/ios-browser), merged with `TabsTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Tabs/`), part of the weekly iOS Critical Health Checks on BrowserStack. The tab tray shows Ecosia's controls and the open tabs, opens a new tab and switches between tabs.

The article used below: https://blog.ecosia.org/ecosia-financial-reports-tree-planting-receipts/, titled "Ecosia's financial reports"

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the empty tab tray.
   Hint: Tap the toolbar's tabs button (`TabToolbar.tabsButton`).
   Expected: The tab tray opens with "Tabs", "Private", Close All (`closeAllTabsButtonTabTray`) and the new tab button (`newTabButtonTabTray`), and one tab: the homepage, whose thumbnail shows Ecosia's globe. Close it with Done (`doneButtonTabTray`).
2. Goal: Open the article in a new tab.
   Hint: In the tab tray, tap the new tab button. Type the article's address in the search field and tap Go.
   Expected: The new tab shows the homepage first. The article loads, and the address bar shows blog.ecosia.org and "tree-planting-receipts".
3. Goal: Open wikipedia.org and example.com in two more new tabs.
   Hint: New tab from the tray each time, then type the address and submit.
   Expected: Each site loads in its own tab; the toolbar's tab counter shows 4.
4. Goal: Check the four tabs in the tray.
   Hint: Open the tab tray.
   Expected: It shows four tabs in a grid, each with a thumbnail, a title and a close button: "Homepage", "Ecosia's financial reports", Wikipedia and Example Domain.
5. Goal: Switch tabs from the tray.
   Hint: Tap the "Homepage" tab, then open the tray again and tap the Wikipedia tab.
   Expected: The app first switches to the homepage tab and shows "Ask, search, browse…", then to Wikipedia with "wikipedia.org" in the address bar.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
