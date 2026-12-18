---
id: 6g2YK6WU8MZnERQt7WbT
title: target.search-term-in-address-bar
folder: iOS / Target 162.0
tags: target, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.search-term-in-address-bar` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 162.0 (FXIOS-17289, 17296, 17371, 17386; conflict #2, `AddressBarState`). The search-term actions move to `ToolbarModernAction`; Ecosia's change (no keyboard re-request, typing kept) has to move with them. Extends `toolbar.search-term-on-results`.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Search "tree planting" from the homepage. Screenshot the address bar.
2. Tap it, type " app" at the end. Screenshot.
3. Drag the keyboard down to dismiss it, wait two seconds. Screenshot.
4. Tap the address bar again, clear it with the clear button, then cancel. Screenshot.

## Expected
The term shows on the results page; typing adds to it; after the drag the keyboard stays down and the typed text is still there; clear empties the field and cancel restores the results page's term. Each step as on main.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
