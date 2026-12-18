---
id: d4ZmQWxyK4i9wdIunzkW
title: update-paths.account-and-impact
folder: iOS / Update paths
tags: update-paths, upgrade, beta-only
priority: P1
platforms: ios
start-on-older-version: yes
---
Source: Ecosia's Firefox upgrade test plan, flow `update-paths.account-and-impact` in `firefox-ios/EcosiaUpgrade/test-plan/areas/update-paths.md` (ecosia/ios-browser). The signed-in account, seed count and impact survive the update.

App: Ecosia for iOS, iPhone, English, signed in. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

Test account: sign in with the email in `ECOSIA_TEST_EMAIL` and the password in `ECOSIA_TEST_PASSWORD`. The account exists on staging only, so this test runs on the beta build; never create an account.

## Start state
The run starts on the previous build of the app (a build of main), freshly installed. The steps set up data on it, then say "Update the app": the build under test is installed over it with the data kept, and the steps after that check the result.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.
0.3. Goal: Sign in with the test account.
   Hint: Tap the avatar (`user_avatar`), wait for the account sheet, tap `account_impact_cta_button`, wait for the sign-in sheet, then type the email from `ECOSIA_TEST_EMAIL` into "Email address" and the password from `ECOSIA_TEST_PASSWORD` into "Password" and tap "Sign in". Never use "Continue with Google" or "Continue with Apple". Close any sheet shown after signing in.
   Expected: The account profile button (`account_profile_button`) shows on the homepage.

## Steps
1. On the main beta build: sign in, search five times. Screenshot the header.
2. Install the upgrade beta build over it, launch.

## Expected
Still signed in, same avatar and seed count (or higher), no sign-in prompt, no extra tab.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple"; sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD` and never create an account.
