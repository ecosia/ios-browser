---
id: AJRnvreXfo3SQz4QpxIM
title: target.iphone-duo
folder: iOS / Target 162.0
tags: target, upgrade, manual
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.iphone-duo` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 159.1 (iPhone Duo layouts). Ecosia's toolbar, homepage and onboarding on an iPhone Duo, closed and open.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. On an iPhone Duo simulator: onboarding, homepage and a website with the device closed, half open and open (`set_posture` in the simulator tool). Screenshot each.

## Expected
Nothing overlaps or is cut off; the app fills the lit screen. Compare with main where main runs on the Duo.

## Notes for automation
- Tagged manual: needs an iPhone Duo. Kept for a person or a later setup; no run selects it.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
