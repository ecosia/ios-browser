---
id: 5satJZwgB4le1cM7lmBR
title: settings.help-center-locale
folder: iOS / Settings
tags: settings, upgrade
priority: P1
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `settings.help-center-locale` in `firefox-ios/EcosiaUpgrade/test-plan/areas/settings.md` (ecosia/ios-browser), origin MOB-5282 item 6. Help links open Ecosia's Help Center in the device language.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open Settings, then the Help Center (or "Hilfe") row.
2. Screenshot the page that opens, including the address bar.

## Expected
The Help Center page is German (URL with the `de` locale or a German page); not the English one.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
