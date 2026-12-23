---
id: 1fp4Jg9oT9E3ek33t4uS
title: payments.paypal
folder: iOS / Payments
tags: payments, upgrade, manual
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `payments.paypal` in `firefox-ios/EcosiaUpgrade/test-plan/areas/payments.md` (ecosia/ios-browser), origin 147 board "Payments → PayPal". PayPal checkout opens the PayPal pop-up.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a page with a PayPal button (PayPal's public checkout demo).
2. Tap the PayPal button. Screenshot.

## Expected
The PayPal window or pop-up opens (a new tab or sheet with paypal.com). Logging in and paying is not needed.

## Notes for automation
- Tagged manual: third-party checkout pages with bot checks. Kept for a person or a later setup; no run selects it.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
