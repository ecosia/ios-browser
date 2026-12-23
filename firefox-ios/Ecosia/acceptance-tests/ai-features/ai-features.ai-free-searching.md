---
id: h93bYffuAwMuCmwUnEfr
title: ai-features.ai-free-searching
folder: iOS / AI features
tags: ai-features, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `ai-features.ai-free-searching` in `firefox-ios/EcosiaUpgrade/test-plan/areas/ai-features.md` (ecosia/ios-browser), origin MOB-5035. AI-free searching switches the AI features off, from the app and from the web.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Turn on AI-free searching in Settings (`Settings.aiFreeSearching.switch`).
2. Open an English page on a German device or any article: check the translate entry points. (Summarize is only offered on physical devices with Apple Intelligence, never in the simulator, so the test does not check it.)
3. Turn it off on ecosia.org's settings page instead, return to the app's settings.

## Expected
With AI-free searching on, translate is gone and the AI overviews switch is greyed out so it cannot be changed; the web setting and the app switch agree.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
