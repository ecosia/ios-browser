---
id: 9VDYasFYV2jHskBTpwNt
title: library.reading-list
folder: iOS / Library
tags: library, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `library.reading-list` in `firefox-ios/EcosiaUpgrade/test-plan/areas/library.md` (ecosia/ios-browser), origin 147 board "Reading list". Pages can be added to and removed from the reading list and open in reader mode.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a Wikipedia article; add it to the reading list from the address bar's reader icon or the menu.
2. Open the reading list, open the item, then remove it.

## Expected
The reader-mode icon appears on supported pages; the item opens in reader mode; removal works.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
