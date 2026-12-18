---
id: buiQIoggHKYf5mnO4Tx9
title: homepage.rotating-titles
folder: iOS / Homepage
tags: homepage, upgrade
priority: P2
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `homepage.rotating-titles` in `firefox-ios/EcosiaUpgrade/test-plan/areas/homepage.md` (ecosia/ios-browser), origin 147 board "NTP → Rotating titles". The homepage headline rotates through the remote titles.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Screenshot the headline (`ntp_rotating_title`).
2. Open a new tab, screenshot its headline. Repeat twice.

## Expected
The headline is German and changes between new tabs (or matches the rotation rules on main).

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
