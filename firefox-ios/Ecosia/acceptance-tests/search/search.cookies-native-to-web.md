---
id: KZyzGHFeGWQq2nffzf62
title: search.cookies-native-to-web
folder: iOS / Search
tags: search, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.cookies-native-to-web` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser), origin template board "Cookies → infos synced between web and native". Settings changed in the app reach ecosia.org: search region, safe search, AI overviews.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. In the app's Settings, change search region, safe search, and AI overviews.
2. Search "test", open ecosia.org's settings page in the same app. Screenshot.

## Expected
The web settings show the values chosen in the app.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
