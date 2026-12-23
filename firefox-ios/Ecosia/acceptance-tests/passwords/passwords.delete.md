---
id: nEcnAvicEgZ7D9xtZasL
title: passwords.delete
folder: iOS / Passwords
tags: passwords, upgrade
priority: P3
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `passwords.delete` in `firefox-ios/EcosiaUpgrade/test-plan/areas/passwords.md` (ecosia/ios-browser). Deleting a saved password.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Save the demo login of a public test form.
   Hint: Open `https://the-internet.herokuapp.com/login`, fill the form with the demo values it publishes, submit, and accept the app's offer to save the password.
2. Open the login form again and tap the username field. The saved login is offered. Screenshot.
3. Settings → Passwords: delete that login. Screenshot the list.
   Hint: If a passcode or Face ID prompt shows, approve it.
4. Open the login form again and tap the username field. Screenshot.

## Expected
The login is offered before it is deleted. Afterwards it's gone from Passwords and isn't offered on the form any more.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never create an account. The only sign-in allowed is the demo login on the test form, with the values the form publishes. Never sign in to Ecosia or anywhere else.
