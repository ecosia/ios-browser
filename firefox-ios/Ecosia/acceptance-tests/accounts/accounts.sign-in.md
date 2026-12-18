---
id: SqzOtBBnbstVZIDTYD12
title: accounts.sign-in
folder: iOS / Accounts
tags: accounts, upgrade, beta-only
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `accounts.sign-in` in `firefox-ios/EcosiaUpgrade/test-plan/areas/accounts.md` (ecosia/ios-browser), merged with `AccountsLoginTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Accounts/`), which runs weekly on BrowserStack. Signing in with an Ecosia account from the homepage header: the sign-in page is Ecosia's, and afterwards the header shows the signed-in state.

App: Ecosia for iOS, iPhone, English. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

Test account: sign in with the email in `ECOSIA_TEST_EMAIL` and the password in `ECOSIA_TEST_PASSWORD`. The account exists on staging only, so this test runs on the beta build; never create an account.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the signed-out homepage.
   Expected: The account button (`account_nav_button`), the seed counter (`seed_count_view`) and the default avatar (`user_avatar`) show at the top of the homepage.
2. Goal: Open the account sheet from the avatar.
   Hint: Tap the avatar (`user_avatar`).
   Expected: A card titled "Seeds symbolize your own impact" (`nudge_card_title`) shows with a description (`nudge_card_description`), a call-to-action button (`nudge_card_cta_button`) and a close button (`nudge_card_close_button`). A sign-in button for your impact (`account_impact_cta_button`) shows below it.
3. Goal: Start signing in.
   Hint: Tap `account_impact_cta_button`.
   Expected: Ecosia's sign-in sheet opens (on `login.ecosia-staging.xyz`), with "Sign in to your Ecosia account", "Continue with Google", "Continue with Apple", an "Email address" field and a Cancel (or Close) button.
4. Goal: Sign in with the test account's email and password.
   Hint: Type the email from `ECOSIA_TEST_EMAIL` into "Email address" and the password from `ECOSIA_TEST_PASSWORD` into "Password", then tap "Sign in".
   Expected: The sheet closes and the account profile button (`account_profile_button`) shows: the app is signed in. The header shows the user's avatar and seed count.
5. Goal: Open the profile page and close it.
   Hint: Tap `account_profile_button`. If a cookie notice appears on the page, tap "Reject non-essential". Close the page with `close_webview_modal_button`.
   Expected: The profile opens in a sheet and closes again, back on the homepage, still signed in.

## Notes for automation
- Signing in can take a few seconds to register; wait for `account_profile_button` instead of a fixed delay.
- The profile page is web content: read it from the screenshot or the web view's accessibility labels.

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type them anywhere else, and never create an account.
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple".
