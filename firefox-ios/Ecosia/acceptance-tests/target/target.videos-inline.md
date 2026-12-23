---
id: TuchbVPfOqxFajP4eF3N
title: target.videos-inline
folder: iOS / Target 162.0
tags: target, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.videos-inline` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 159.1 (FXIOS-15411). Videos on websites play inline.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Open a page with an HTML5 video (for example a Wikipedia article with a video), tap play.

## Expected
The video plays inside the page; fullscreen is still available.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
