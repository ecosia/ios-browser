---
id: mDvNihl296mDXrjUqord
title: menu.context-menu
folder: iOS / Menu
tags: menu, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `menu.context-menu` in `firefox-ios/EcosiaUpgrade/test-plan/areas/menu.md` (ecosia/ios-browser), origin 160.1 FXIOS-14918. Long-pressing a link shows the link menu with "Open in Private Tab".

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. On a Wikipedia page, long-press a link. Screenshot.
2. Choose "Open in Private Tab".

## Expected
The menu has open in new tab, open in private tab, copy, share; the link opens in a private tab.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
