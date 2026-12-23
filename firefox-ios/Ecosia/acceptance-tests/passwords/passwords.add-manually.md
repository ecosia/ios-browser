---
id: vnHvZ5xtIupejEcS45AT
title: passwords.add-manually
folder: iOS / Passwords
tags: passwords, upgrade
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `passwords.add-manually` in `firefox-ios/EcosiaUpgrade/test-plan/areas/passwords.md` (ecosia/ios-browser), origin 147 board "Passwords → Add password". Add a password from the passwords screen.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
{{dismiss-dialogs}}

## Steps
1. Settings → Passwords (approve the passcode prompt on the simulator: Features → Face ID → Matching Face, or `xcrun simctl spawn <udid> notifyutil -p com.apple.BiometricKit_Sim.pearl.match`).
2. Add a login for `https://example.com` with a made-up username and password. Screenshot the list.

## Expected
The login is listed and can be opened, revealed and copied.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
{{cookies}}
- Never tap ads, never sign in and never create an account.
