---
id: 9mN2xihOU1Za88ihirkV
title: target.toolbar-translucency
folder: iOS / Target 162.0
tags: target, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `target.toolbar-translucency` in `firefox-ios/EcosiaUpgrade/test-plan/targets/162.0.md` (ecosia/ios-browser), origin inventory 162.0 (FXIOS-17339; conflict #1, `BrowserViewController`). Upstream's blur change meets Ecosia's translucent bottom bar.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. With the address bar at the bottom: homepage and a website, light and dark, keyboard up and down. Screenshot each.
2. Settings → Toolbar → top, then repeat.

## Expected
The bar backgrounds look like main's, apart from one intended change: the top bar's blur looks the same on the homepage and on web pages. No bar is without a background or has a double one.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
