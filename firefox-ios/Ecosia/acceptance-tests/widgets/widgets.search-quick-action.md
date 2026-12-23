---
id: uBagQLgniamSosOHCZEY
title: widgets.search-quick-action
folder: iOS / Widgets
tags: widgets, upgrade
priority: P1
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `widgets.search-quick-action` in `firefox-ios/EcosiaUpgrade/test-plan/areas/widgets.md` (ecosia/ios-browser), origin 147 board "Widgets". The "search in Ecosia" quick action widget can be added and opens a search.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Go to the home screen (swipe up from the bottom edge). Long-press an empty area → Edit → Add Widget → search "Ecosia" → "Schnellaktionen" ("Quick Actions" on an English device) → Add Widget.
2. Tap Done, then tap the widget. Screenshot the app.

## Expected
The widget (gallery name "Schnellaktionen", or "Quick Actions" on an English device) shows "In Ecosia suchen" (or "Search in Ecosia" on an English device) with Ecosia's logo; tapping it opens a new tab ready to search, as on main.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
