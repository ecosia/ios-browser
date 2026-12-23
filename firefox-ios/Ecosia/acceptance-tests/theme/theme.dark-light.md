---
id: hHiB1JonVy4rUEjC8SOF
title: theme.dark-light
folder: iOS / Theme
tags: theme, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `theme.dark-light` in `firefox-ios/EcosiaUpgrade/test-plan/areas/theme.md` (ecosia/ios-browser), origin 147 board "Ecosia Theme". The app follows the system's dark and light mode.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Homepage and a website in light mode: screenshot.
2. Switch the simulator to dark (`xcrun simctl ui <udid> appearance dark`): screenshot the same screens. Send Ecosia to the background and bring it back before the dark screenshots (Ecosia not switching while it stays open is tracked separately as MOB-5456).

## Expected
Both modes use Ecosia's colours as on main; no Firefox purple, no unreadable text.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
