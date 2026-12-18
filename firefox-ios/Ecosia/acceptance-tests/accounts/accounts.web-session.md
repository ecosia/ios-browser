---
id: 9uJ3LOGmLlfg0vUbKrHb
title: accounts.web-session
folder: iOS / Accounts
tags: accounts, upgrade, beta-only
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `accounts.web-session` in `firefox-ios/EcosiaUpgrade/test-plan/areas/accounts.md` (ecosia/ios-browser), merged with `AccountsLoginTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Accounts/`), which runs weekly on BrowserStack. The app's sign-in carries over to Ecosia's website.

App: Ecosia for iOS, iPhone, English. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

Test account: sign in with the email in `ECOSIA_TEST_EMAIL` and the password in `ECOSIA_TEST_PASSWORD`. The account exists on staging only, so this test runs on the beta build; never create an account.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.
0.3. Goal: Sign in with the test account.
   Hint: Tap the avatar (`user_avatar`), wait for the account sheet, tap `account_impact_cta_button`, wait for the sign-in sheet, then type the email from `ECOSIA_TEST_EMAIL` into "Email address" and the password from `ECOSIA_TEST_PASSWORD` into "Password" and tap "Sign in". Never use "Continue with Google" or "Continue with Apple". Close any sheet shown after signing in.
   Expected: The account profile button (`account_profile_button`) shows on the homepage.

## Steps
1. Goal: Search "test" and check that the results page knows you're signed in.
   Hint: Tap the homepage search field, type "test", submit with the keyboard's Go key. Then open the navigation menu at the top of the results page ("Show navigation menu").
   Expected: An Ecosia results page loads. Its navigation menu shows "Your Profile": the website shows the user as signed in without asking to sign in again. Close the menu with "Close navigation menu".
2. Goal: Go back to the homepage and check it's still signed in.
   Hint: Tap the toolbar's Back button.
   Expected: The homepage shows with its Customize button, the avatar (`user_avatar`), the account button (`account_nav_button`) and the account profile button (`account_profile_button`).

## Notes for automation
- Results pages are web content: read them from the screenshot or the web view's accessibility labels.

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type them anywhere else, and never create an account.
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple".
