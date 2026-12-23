---
id: 6fL1ECbMiVIellCAnP5z
title: target.address-bar-gestures
folder: iOS / Target 162.0
tags: target, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.address-bar-gestures` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 162.0 (FXIOS-17433, 17450). Two upstream fixes for the address bar gestures Ecosia keeps on (MOB-5042).

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a long website and scroll down until the toolbar minimizes. Swipe right on the minimized toolbar. Screenshot.
2. Open two tabs. Close the current one with the address bar gesture. Screenshot.

## Expected
Step 1 opens a new tab and the app keeps responding (no freeze or crash); after step 2 the toolbar is still there.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
