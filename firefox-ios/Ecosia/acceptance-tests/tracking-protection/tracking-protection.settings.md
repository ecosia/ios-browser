---
id: 0z6344Iu59D3wcldqbbU
title: tracking-protection.settings
folder: iOS / Tracking protection
tags: tracking-protection, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `tracking-protection.settings` in `firefox-ios/EcosiaUpgrade/test-plan/areas/tracking-protection.md` (ecosia/ios-browser). Standard and strict protection settings persist.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Settings → tracking protection. Screenshot. Switch to strict, relaunch, check.

## Expected
The same options as main; the choice persists.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
