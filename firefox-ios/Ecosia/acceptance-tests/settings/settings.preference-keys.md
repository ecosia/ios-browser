---
id: vZmM6nQMqeQ7J2rKMddP
title: settings.preference-keys
folder: iOS / Settings
tags: settings, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `settings.preference-keys` in `firefox-ios/EcosiaUpgrade/test-plan/areas/settings.md` (ecosia/ios-browser), origin Confluence Firefox Upgrades step 6.4. Settings that Ecosia stores under Firefox's preference keys keep working after upstream changed or renamed keys.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Toggle each switch in Settings (search suggestions, AI overviews `Settings.aiOverviews.switch`, AI-free searching `Settings.aiFreeSearching.switch`, close private tabs, start at home and every other switch on the Settings list and on the screens it opens: Search, Translation, Homepage and its Shortcuts, Appearance, Tracking Protection, Data Management).
2. Kill the app (swipe it away in the app switcher), launch it again, open Settings.

## Expected
Every switch kept its value after the relaunch (for start at home only its kept value is checked, not which screen opens), and, where the app itself shows the effect, it applies: search suggestions stop appearing when turned off, AI-free searching removes the AI Chat suggestion, Close Private Tabs closes private tabs when leaving private browsing, Climate Impact and Shortcuts leave the homepage, and Offer to Open Copied Links offers a copied link when returning to the app. Do not expect the chosen opening screen to show after the relaunch: that it has no effect is a known bug, MOB-5384.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
