---
id: 4dQUJdfjNWnY9DhoX4TV
title: toolbar.share-and-reload
folder: iOS / Toolbar
tags: toolbar, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `toolbar.share-and-reload` in `firefox-ios/EcosiaUpgrade/test-plan/areas/toolbar.md` (ecosia/ios-browser), origin MOB-5038 (share icon). The address bar's share and reload actions work.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a page, tap the share button. Screenshot the share sheet, close it.
2. Reload the page from the address bar.

## Expected
The share icon is the Apple share icon; the share sheet opens with the page URL; reload reloads.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
