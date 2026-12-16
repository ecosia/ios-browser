---
id: SQiUu71PtK6ZYDYYZShe
title: chc.bookmarks
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `BookmarksTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Bookmarks/`), part of the weekly iOS Critical Health Checks on BrowserStack. Bookmarks start empty, a page can be bookmarked and opened from Bookmarks, and removing it brings back the empty state.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone, signed out.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check that Bookmarks is empty.
   Hint: Open the main menu (`TabToolbar.menuButton`) and tap Bookmarks (`MainMenu.Bookmarks`).
   Expected: Bookmarks shows its empty state: "No bookmarks yet", "Learn more", "Import bookmarks", the two bottom buttons (`libraryPanelBottomLeftButton`, `bookmarksPanelBottomRightButton`) and Done. Close it with Done.
2. Goal: Bookmark https://www.ecosia.org/.
   Hint: Open the page from the address bar, then bookmark it from the main menu.
   Expected: The app confirms the bookmark.
3. Goal: Open the bookmark from Bookmarks.
   Hint: Main menu → Bookmarks, tap the first bookmark (`BookmarksPanel.BookmarksCell_0`).
   Expected: Bookmarks lists the page. Tapping it loads ecosia.org: the address bar shows "ecosia" and the toolbar's Back button is enabled.
4. Goal: Go back to the homepage.
   Hint: Tap the toolbar's Back button.
   Expected: The homepage shows with the search field "Ask, search, browse…", the Customize button and the search icon.
5. Goal: Remove the bookmark.
   Hint: Main menu → Bookmarks, tap Edit (`bookmarksPanelBottomRightButton`), remove the bookmark and confirm Delete, then tap the bottom right button again to finish editing and close with Done.
   Expected: The bookmark is gone.
6. Goal: Check that Bookmarks is empty again.
   Hint: Main menu → Bookmarks.
   Expected: The same empty state as in step 1. Close it with Done.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never sign in.
