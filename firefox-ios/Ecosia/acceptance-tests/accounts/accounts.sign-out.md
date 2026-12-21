---
id: zx7IbRJvg4LwA3wkmKDg
title: accounts.sign-out
folder: iOS / Accounts
tags: accounts, upgrade, beta-only
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `accounts.sign-out` in `firefox-ios/EcosiaUpgrade/test-plan/areas/accounts.md` (ecosia/ios-browser), merged with `AccountsLoginTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Accounts/`), which runs weekly on BrowserStack. Signing out in the app signs out on Ecosia's website too (the app recognises the website's ESID session cookie; fixed by MOB-5409 in Ecosia's Jira, builds without that fix leave the website signed in).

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
1. Goal: Sign out.
   Hint: Tap `account_nav_button`, then the sign-out button (`account_sign_out_button`).
   Expected: The app is signed out: the header shows the default avatar and the sign-in button for your impact (`account_impact_cta_button`) shows again.
2. Goal: Check that the website is signed out too.
   Hint: Search "trees" from the homepage search field, then open the results page's navigation menu ("Show navigation menu").
   Expected: The menu offers to sign in and shows no "Your Profile".

## Notes for automation
- Results pages are web content: read them from the screenshot or the web view's accessibility labels.

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type them anywhere else, and never create an account.
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple".
