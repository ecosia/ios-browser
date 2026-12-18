---
id: 2tDOTQrVsrpSXcDg3nGG
title: tabs.close-and-undo
folder: iOS / Tabs
tags: tabs, upgrade, chc
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `tabs.close-and-undo` in `firefox-ios/EcosiaUpgrade/test-plan/areas/tabs.md` (ecosia/ios-browser), merged with `TabsTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Tabs/`), part of the weekly iOS Critical Health Checks on BrowserStack. Closing a tab from the tray, undoing it, swiping a tab away, and closing all tabs.

The article used below: https://blog.ecosia.org/ecosia-financial-reports-tree-planting-receipts/, titled "Ecosia's financial reports"

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Open the article and wikipedia.org in two new tabs.
   Hint: Toolbar tabs button (`TabToolbar.tabsButton`) → new tab (`newTabButtonTabTray`), type the address, Go; again for wikipedia.org.
   Expected: The toolbar's tab counter shows 3.
2. Goal: Close a tab and undo it.
   Hint: Open the tab tray and tap the article tab's close button. Tap "Undo" on the toast if one shows; otherwise reopen the article from History's "Recently Closed" list (it opens in a new tab). The new tab tray (Firefox's tabTrayUIExperiments, on by default) shows no Undo toast by design.
   Expected: After closing, the tray shows two tabs. After restoring, it shows three again, the article among them.
3. Goal: Swipe a tab away.
   Hint: In the tray, swipe the Wikipedia tab to the left.
   Expected: The tray shows two tabs; Wikipedia is gone.
4. Goal: Close all tabs.
   Hint: Tap Close All (`closeAllTabsButtonTabTray`) and confirm.
   Expected: The app shows the homepage with "Ask, search, browse…", and the toolbar's tab counter shows 1.

## Notes for automation
- If no Undo toast appears in step 2, record it, then reopen the article from History's "Recently Closed" list (it opens in a new tab): the check is that the tab can be restored, not the toast's timing.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
