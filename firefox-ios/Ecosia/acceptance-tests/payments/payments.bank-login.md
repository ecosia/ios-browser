---
id: XFpeWG38msh5iwGXozkI
title: payments.bank-login
folder: iOS / Payments
tags: payments, upgrade, manual
priority: P3
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `payments.bank-login` in `firefox-ios/EcosiaUpgrade/test-plan/areas/payments.md` (ecosia/ios-browser), origin 147 board "Payments → bank accounts". Bank login pages and pop-ups open.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a bank's public online-banking login page that uses a pop-up or redirect.

## Expected
The login page or pop-up opens and is usable. Don't enter anything.

## Notes for automation
- Tagged manual: third-party bank pages with bot checks. Kept for a person or a later setup; no run selects it.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
