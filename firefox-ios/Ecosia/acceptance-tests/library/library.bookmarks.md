---
id: SQiUu71PtK6ZYDYYZShe
title: library.bookmarks
folder: iOS / Library
tags: library, upgrade, chc
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `library.bookmarks` in `firefox-ios/EcosiaUpgrade/test-plan/areas/library.md` (ecosia/ios-browser), merged with `BookmarksTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Bookmarks/`), part of the weekly iOS Critical Health Checks on BrowserStack. Bookmarks starts empty; pages can be bookmarked, opened, renamed, moved into a folder and deleted, and bookmarks survive a relaunch.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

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
2. Goal: Bookmark wikipedia.org and example.com.
   Hint: Open each from the address bar, then bookmark it from the main menu.
   Expected: The app confirms each bookmark.
3. Goal: Open a bookmark.
   Hint: Main menu → Bookmarks, tap the wikipedia.org bookmark.
   Expected: Bookmarks lists both pages. Tapping one loads wikipedia.org: the address bar shows "wikipedia.org" and the toolbar's Back button is enabled.
4. Goal: Rename the example.com bookmark to "Example renamed".
   Hint: Main menu → Bookmarks, tap Edit (`bookmarksPanelBottomRightButton`), open the example.com bookmark and change its title. Save.
   Expected: Bookmarks lists "Example renamed".
5. Goal: Create a folder "Trees" and move "Example renamed" into it.
   Hint: Still in edit mode, add a new folder named "Trees". Open "Example renamed" and choose "Trees" as its folder. Save, finish editing.
   Expected: Bookmarks lists the folder "Trees" and the wikipedia.org bookmark; the folder holds "Example renamed".
6. Goal: Check the bookmarks survive a relaunch.
   Hint: Kill the app, launch it again, then main menu → Bookmarks.
   Expected: The same bookmarks and folder as in step 5.
7. Goal: Delete everything.
   Hint: Tap Edit, delete the folder (confirm Delete) and the wikipedia.org bookmark, finish editing.
   Expected: Bookmarks shows the empty state from step 1. Close it with Done.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
