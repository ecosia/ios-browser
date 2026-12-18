---
id: 7GHyPfmEo24V4IoI2FNR
title: library.bookmarks-import-export
folder: iOS / Library
tags: library, upgrade, chc
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `library.bookmarks-import-export` in `firefox-ios/EcosiaUpgrade/test-plan/areas/library.md` (ecosia/ios-browser), merged with `BookmarksImportExport` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Bookmarks/`), part of the weekly iOS Critical Health Checks on BrowserStack. Bookmarks export to an HTML file in Files and import back from it.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Bookmark https://www.ecosia.org/ and open Bookmarks.
   Hint: Open the page from the address bar, bookmark it from the main menu (`TabToolbar.menuButton`), then main menu → Bookmarks (`MainMenu.Bookmarks`).
   Expected: Bookmarks lists the page.
2. Goal: Export the bookmarks to Files.
   Hint: Tap the bottom left button (`libraryPanelBottomLeftButton`). Then "Export bookmarks", "Save to Files" in the share sheet, and Save. If Files asks to replace an existing file, tap "Replace".
   Expected: The menu offers "Export bookmarks", "Import bookmarks" and "Cancel". After saving, the app is back on Bookmarks.
3. Goal: Delete the bookmark.
   Hint: Tap Edit (`bookmarksPanelBottomRightButton`), delete the bookmark and confirm, finish editing.
   Expected: Bookmarks shows its empty state.
4. Goal: Import the exported file.
   Hint: Tap the bottom left button again, then "Import bookmarks", and pick the file "Bookmarks" (an HTML file) in Files.
   Expected: The import finishes and Bookmarks shows a folder of imported bookmarks.
5. Goal: Check the imported bookmark.
   Hint: Open the imported folder.
   Expected: It contains "Ecosia - the search engine that plants trees".

## Notes for automation
- The Files picker and share sheet are iOS system screens; read them from the screenshot or their accessibility labels.
- Save only to "On My iPhone", never to iCloud.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
