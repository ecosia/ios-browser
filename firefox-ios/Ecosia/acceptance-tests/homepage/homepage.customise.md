---
id: HFjoXcjWCZFZV9aE7X38
title: homepage.customise
folder: iOS / Homepage
tags: homepage, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `homepage.customise` in `firefox-ios/EcosiaUpgrade/test-plan/areas/homepage.md` (ecosia/ios-browser). The customise button opens homepage settings, and turning sections off hides them.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.
0.3. Goal: Give the homepage a shortcut that can disappear and come back.
   Hint: A visited site doesn't become a shortcut on its own. Open wikipedia.org, add it as a shortcut from the context menu, then go back to the homepage.
   Expected: The homepage shows a Wikipedia shortcut.

## Steps
1. Tap the customise button (`ntp_customize_button`). Screenshot.
2. Turn off the impact counter (or "Climate impact") and shortcuts, go back to the homepage. Screenshot.
3. Turn them on again.

## Expected
The same rows as main; sections disappear when off and come back when on; the homepage has no empty gaps where they were.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
