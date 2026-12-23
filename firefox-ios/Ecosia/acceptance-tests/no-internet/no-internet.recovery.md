---
id: 5G8mSXmoXjGkFR4PEXEc
title: no-internet.recovery
folder: iOS / No internet
tags: no-internet, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `no-internet.recovery` in `firefox-ios/EcosiaUpgrade/test-plan/areas/no-internet.md` (ecosia/ios-browser). Reconnecting recovers.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Turn the network off (MobileBoost's offline mode) and open `https://www.ecosia.org`. The app's error page shows instead of the website. Screenshot.
2. Turn the network on again and reload from the error page or the address bar. Screenshot.

## Expected
After step 1 an error page shows, whether Ecosia's own or the browser's (MOB-5476). After step 2 the website loads and the error page is gone.

## Notes for automation
- "Network off" is MobileBoost's offline mode, for step 1 only. On iOS every request of the app fails while the system still reports a connection.
- "Network off" is MobileBoost's offline mode from that step on. On iOS every request of the app fails while the system still reports a connection.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
