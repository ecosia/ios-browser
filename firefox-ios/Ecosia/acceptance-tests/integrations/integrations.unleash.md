---
id: 5uLSwnqLaY0ftZRphgut
title: integrations.unleash
folder: iOS / Integrations
tags: integrations, upgrade, manual
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `integrations.unleash` in `firefox-ios/EcosiaUpgrade/test-plan/areas/integrations.md` (ecosia/ios-browser), origin Confluence "Unleash for Napps". Unleash flags load and apply.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. On a debug build, Settings → Debug - Unleash: refresh and read the identifier and flag states.

## Expected
Flags load; the same variants as main for the same identifier.

## Notes for automation
- Tagged manual: needs the app's network traffic, which a MobileBoost run can't inspect. Kept for a person or a later setup; no run selects it.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
