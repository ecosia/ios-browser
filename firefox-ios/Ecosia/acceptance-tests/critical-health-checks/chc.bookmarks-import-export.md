---
id: 7GHyPfmEo24V4IoI2FNR
title: chc.bookmarks-import-export
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `BookmarksImportExport` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Bookmarks/`), part of the weekly iOS Critical Health Checks on BrowserStack (iOS 18 and 26 setups). Bookmarks can be exported to an HTML file in Files and imported back from it.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone, signed out.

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
3. Goal: Import the exported file.
   Hint: Tap the bottom left button again, then "Import bookmarks", and pick the file "Bookmarks" (an HTML file) in Files.
   Expected: The import finishes and Bookmarks shows a folder of imported bookmarks.
4. Goal: Check the imported bookmark.
   Hint: Open the imported folder.
   Expected: It contains "Ecosia - the search engine that plants trees".

## Notes for automation
- The Files picker and share sheet are iOS system screens; read them from the screenshot or their accessibility labels.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never sign in. Save only to "On My iPhone", never to iCloud.
