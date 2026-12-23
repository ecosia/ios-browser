---
id: IJkAmlZxxm5ORbsGyQ81
title: toolbar.collapse-on-scroll
folder: iOS / Toolbar
tags: toolbar, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `toolbar.collapse-on-scroll` in `firefox-ios/EcosiaUpgrade/test-plan/areas/toolbar.md` (ecosia/ios-browser), origin 147 board comment (collapsed bar on results). Scrolling a page collapses the toolbar and scrolling up brings it back.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Search "trees", scroll down the results. Screenshot.
2. Scroll up. Screenshot.

## Expected
The toolbar collapses and returns like on main; results page content stays readable above the collapsed bar.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
