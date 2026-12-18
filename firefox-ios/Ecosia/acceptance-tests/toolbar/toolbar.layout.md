---
id: 5Cy6oQrcHBuvkQQYJ2p0
title: toolbar.layout
folder: iOS / Toolbar
tags: toolbar, upgrade
priority: P1
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `toolbar.layout` in `firefox-ios/EcosiaUpgrade/test-plan/areas/toolbar.md` (ecosia/ios-browser), origin inventory 159.1 (toolbar tab icon enhancement). The toolbar and address bar have Ecosia's buttons, icons and order.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Homepage: screenshot the toolbar.
2. Open `https://www.ecosia.org`: screenshot the address bar and toolbar.
3. Focus the address bar: screenshot.

## Expected
The same buttons in the same order as main (back, forward, history or new tab, tabs count, menu), every button has its icon, the tab counter shows the right number. Upstream's Acorn icon refresh is fine where Ecosia doesn't replace the icon.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
