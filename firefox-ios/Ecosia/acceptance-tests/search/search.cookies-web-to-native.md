---
id: 6w70l69euVivAkrSfLhs
title: search.cookies-web-to-native
folder: iOS / Search
tags: search, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.cookies-web-to-native` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser), origin template board "Cookies → infos synced between web and native". Settings changed on ecosia.org reach the app: search region, safe search, autocomplete, cookie consent, search count.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. On ecosia.org's settings page inside the app, change region, safe search and autocomplete, and answer the cookie consent.
2. Open the app's Settings. Screenshot.

## Expected
The app's Settings show the web values; the consent isn't asked again in the app.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
