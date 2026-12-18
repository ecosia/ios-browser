---
id: do7IQBG5RjrKEZQHyGfZ
title: update-paths.browsing-data
folder: iOS / Update paths
tags: update-paths, upgrade
priority: P1
platforms: ios
start-on-older-version: yes
---
Source: Ecosia's Firefox upgrade test plan, flow `update-paths.browsing-data` in `firefox-ios/EcosiaUpgrade/test-plan/areas/update-paths.md` (ecosia/ios-browser), origin 147 board "Upgrade from earlier version → Stored infos are fully persisted". Tabs (normal and private), history, bookmarks, reading list, shortcuts (top sites and pinned) and passwords survive the update.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
The run starts on the previous build of the app (a build of main), freshly installed. The steps set up data on it, then say "Update the app": the build under test is installed over it with the data kept, and the steps after that check the result.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. On the previous build (main): open five tabs and two private tabs (with "close private tabs" off), visit sites, add two bookmarks in a folder, add a reading-list item, pin a shortcut, remove another, save a password. Screenshot tab tray, bookmarks, history, homepage.
2. Update the app (the build under test is installed over it, data kept) and launch it. Screenshot the same screens.

## Expected
Everything is still there, in the same order; the selected tab is the same; pinned and removed shortcuts kept their state.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
