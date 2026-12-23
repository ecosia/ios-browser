---
id: LVdkGgHX41O70J4n59dj
title: launch.default-browser-after-searches
folder: iOS / Launch
tags: launch, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `launch.default-browser-after-searches` in `firefox-ios/EcosiaUpgrade/test-plan/areas/launch.md` (ecosia/ios-browser), origin 147 board "Default Browser Screen". The default-browser screen appears after the search threshold, once.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Search 50 times (a loop of short queries), opening a new tab between some of them.
2. Screenshot when the default-browser screen appears; dismiss it; search again.

## Expected
It appears once the threshold is passed and not again after dismissing.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
