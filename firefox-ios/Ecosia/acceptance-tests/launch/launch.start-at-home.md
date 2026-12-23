---
id: 1lziUwxoqtv754XWo8o1
title: launch.start-at-home
folder: iOS / Launch
tags: launch, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `launch.start-at-home` in `firefox-ios/EcosiaUpgrade/test-plan/areas/launch.md` (ecosia/ios-browser). Start-at-home opens the homepage after the app was in the background long enough.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a website. Settings → Customization → start at home: after four hours (or the shortest option).
2. Background the app, change the simulator clock or wait, reopen.

## Expected
The homepage after the interval; the website before it.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
