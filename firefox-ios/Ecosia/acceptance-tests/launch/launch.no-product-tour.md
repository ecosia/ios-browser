---
id: 5NAVHxzgeX3cD30hrbjs
title: launch.no-product-tour
folder: iOS / Launch
tags: launch, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `launch.no-product-tour` in `firefox-ios/EcosiaUpgrade/test-plan/areas/launch.md` (ecosia/ios-browser), origin 147 board "No Product Tour after it". After the welcome screen there's no product tour: no first-search homepage, no spotlights.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"). Don't close anything the app shows after that: the steps check it.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field.
0.2. Goal: Dismiss iOS system dialogs with their negative option ("Not now", "Don't Allow"). Don't dismiss anything the app itself shows, such as a tour screen, tooltip, spotlight or promotion, before taking a screenshot of it.

## Steps
1. After "Maybe later" on the welcome screen, look at what shows first. Screenshot.
2. Search once from the homepage and wait for the results. Screenshot.
3. Open a new tab. Screenshot.
   Hint: If something covers the app at any step, take a screenshot, note its text, and only then close it to go on.

## Expected
The homepage shows right after the welcome screen. No product tour screen, no special homepage for the first search and no spotlight overlay shows at any step; one of these fails the test, even if it can be closed. List any other tooltip with its text and screenshot: whether main shows it too is left to MobileBoost's visual check.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
