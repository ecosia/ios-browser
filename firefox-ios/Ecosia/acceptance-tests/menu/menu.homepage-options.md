---
id: dh1936VJ1LR7WLeCpm3p
title: menu.homepage-options
folder: iOS / Menu
tags: menu, upgrade, chc, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `menu.homepage-options` in `firefox-ios/EcosiaUpgrade/test-plan/areas/menu.md` (ecosia/ios-browser), merged with `NTPTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/NTP/`), part of the weekly iOS Critical Health Checks on BrowserStack. The main menu on the homepage has Ecosia's options, each with an icon, and each opens the right screen.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the main menu on the homepage.
   Hint: Open the main menu (`TabToolbar.menuButton`).
   Expected: It lists Bookmarks, History, Downloads, Passwords, Help, Report an issue and Settings (`MainMenu.Bookmarks`, `MainMenu.History`, `MainMenu.Downloads`, `MainMenu.Passwords`, `MainMenu.Help`, `MainMenu.ReportIssue`, `MainMenu.Settings`), each with an icon. Nothing from Firefox (no Firefox account, no VPN). Close the menu.
2. Goal: Open Bookmarks, History and Downloads from the menu.
   Hint: Open each from the menu, check it, close it with Done.
   Expected: Each opens the library on its own tab, titled "Bookmarks", "History" and "Downloads".
3. Goal: Open Settings from the menu.
   Hint: Close it with Done.
   Expected: The settings screen opens, titled "Settings", with Ecosia's sections.
4. Goal: Open Help from the menu.
   Expected: Ecosia's Help Center opens in a tab (a page on ecosia.helpscoutdocs.com or support.ecosia.org, in English). Go back to the homepage.

## Notes for automation
- Help Center is web content; check the page's title or address, not its articles.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
