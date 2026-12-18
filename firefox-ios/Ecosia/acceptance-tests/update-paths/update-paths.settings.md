---
id: PSfeOuSrmaPHV8xedCCy
title: update-paths.settings
folder: iOS / Update paths
tags: update-paths, upgrade
priority: P1
platforms: ios
start-on-older-version: yes
---
Source: Ecosia's Firefox upgrade test plan, flow `update-paths.settings` in `firefox-ios/EcosiaUpgrade/test-plan/areas/update-paths.md` (ecosia/ios-browser), origin template board "Upgrade from earlier version → Settings". Settings survive the update: search engine, search region, safe search, AI overviews, AI-free searching, address bar position, start at home, theme, tracking protection, close private tabs, analytics opt-out.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
The run starts on the previous build of the app (a build of main), freshly installed. The steps set up data on it, then say "Update the app": the build under test is installed over it with the data kept, and the steps after that check the result.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. On the previous build (main), change each of those settings away from its default. Screenshot Settings.
2. Update the app (the build under test is installed over it, data kept) and launch it, open Settings. Screenshot.

## Expected
Every value is unchanged.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
