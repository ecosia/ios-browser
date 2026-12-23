---
id: FEDGtOalLpm6h79aZURa
title: tabs.close-private-setting
folder: iOS / Tabs
tags: tabs, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `tabs.close-private-setting` in `firefox-ios/EcosiaUpgrade/test-plan/areas/tabs.md` (ecosia/ios-browser), origin 147 board "Close Private Tabs". "Close private tabs" decides whether private tabs survive leaving private mode or a relaunch.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. With the setting off, open a private tab, relaunch, check private tabs.
2. Turn it on, open a private tab, relaunch, check again.

## Expected
Off: the private tab is still there; on: it's gone.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
