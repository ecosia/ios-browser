---
id: PMVGvb2lpkMV1MUlJxIg
title: ai-features.summarize-on-device
folder: iOS / AI features
tags: ai-features, upgrade, manual
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `ai-features.summarize-on-device` in `firefox-ios/EcosiaUpgrade/test-plan/areas/ai-features.md` (ecosia/ios-browser). Summarize a page with the on-device model, on a device that supports it.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. On a simulator or device with Apple Intelligence available, open a long article (`https://en.wikipedia.org/wiki/Tree`).
2. Open the main menu and choose Summarize (or the page action). Screenshot the summary.

## Expected
A summary appears; nothing mentions a hosted service or a Mozilla account. If the simulator has no on-device model, mark it blocked and check `ai-features.summarize-hidden` instead.

## Notes for automation
- Tagged manual: needs Apple Intelligence, which simulators don't have. Kept for a person or a later setup; no run selects it.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
