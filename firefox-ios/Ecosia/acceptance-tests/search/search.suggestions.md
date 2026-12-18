---
id: s5LTf0IgqEDkFDgV6zdL
title: search.suggestions
folder: iOS / Search
tags: search, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.suggestions` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser). Search suggestions appear while typing and can be turned off.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Type "tree" in the address bar. Screenshot the suggestions (`searchSuggestion` rows, the AI chat row `searchSuggestion_aiChat` if present).
2. Turn off search suggestions in Settings and type again.

## Expected
Suggestions from Ecosia appear and tapping one searches it; none after turning them off. No Firefox Suggest results.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
