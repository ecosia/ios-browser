---
id: IakGZQPrq6kD029z6fE9
title: ai-features.hub
folder: iOS / AI features
tags: ai-features, upgrade
priority: P1
platforms: ios
locale: de
---
Source: Ecosia's Firefox upgrade test plan, flow `ai-features.hub` in `firefox-ios/EcosiaUpgrade/test-plan/areas/ai-features.md` (ecosia/ios-browser). The AI controls hub shows only translations and summaries.

App: Ecosia for iOS, iPhone, German, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test. The app runs in German (launch arguments); the device itself stays English, so iOS system screens and the keyboard are English.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open Settings and the AI controls (Search section: translation and summary rows). Screenshot.
2. Toggle Translation off, open an English page, check there is no translate button; toggle it back.

## Expected
Only translation and summary controls; no Quick Answers, Lens, chatbot or Firefox AI rows; each switch takes effect.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
