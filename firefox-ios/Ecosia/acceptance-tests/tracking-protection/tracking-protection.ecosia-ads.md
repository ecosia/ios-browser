---
id: 1mWkp4QTH1j4aHw1b7vz
title: tracking-protection.ecosia-ads
folder: iOS / Tracking protection
tags: tracking-protection, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `tracking-protection.ecosia-ads` in `firefox-ios/EcosiaUpgrade/test-plan/areas/tracking-protection.md` (ecosia/ios-browser), origin diary 162.md (ad blocker out). Ecosia's search ads are not blocked.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Search "running shoes". Screenshot the top of the results. Don't tap an ad (diary 162.md, 2026-11-01 traps).

## Expected
Ads show on the results, as on main, in both standard and strict protection.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
