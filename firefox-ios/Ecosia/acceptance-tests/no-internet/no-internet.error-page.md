---
id: nppZxBpQMZMu1jr6bFsz
title: no-internet.error-page
folder: iOS / No internet
tags: no-internet, upgrade
priority: P1
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `no-internet.error-page` in `firefox-ios/EcosiaUpgrade/test-plan/areas/no-internet.md` (ecosia/ios-browser), origin 147 board "No internet" (MOB-1882). Without a connection the app shows Ecosia's offline page.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Turn the network off (MobileBoost's offline mode). Open `https://www.ecosia.org`. Screenshot.
2. Search from the homepage. Screenshot.

## Expected
On both steps the browser's error page shows ("Die Netzwerkverbindung wurde unterbrochen." with "Nochmals versuchen"), its text is German, and it shows no Firefox branding (no Firefox name or logo). Ecosia's own offline page was lost in an earlier Firefox upgrade (MOB-5476 tracks bringing it back), so accept the browser's error page for now. The `error_view_image` toast is not used when a page fails to load: don't look for it. Whether it matches main is left to MobileBoost's visual check.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Network off" is MobileBoost's offline mode from that step on. On iOS every request of the app fails while the system still reports a connection.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
