---
id: cnXiTDukQ4cqLeMuidZu
title: search.default-engine
folder: iOS / Search
tags: search, upgrade
priority: P1
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `search.default-engine` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser). Ecosia is the default search engine and the engine picker lists Ecosia's providers.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Settings → Search → default search engine (`Settings.Search.defaultSearchEngine`). Screenshot.
2. Go back without changing it.

## Expected
Ecosia is selected; the list matches main. Firefox's search config v3 must not change the default (inventory 160.1).

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
