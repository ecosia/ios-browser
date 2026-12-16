---
id: SqzOtBBnbstVZIDTYD12
title: accounts.login
folder: Accounts
tags: accounts
priority: P1
platforms: ios
---
Source: `AccountsLoginTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Accounts/`), which runs weekly on BrowserStack. Signing in with an Ecosia account from the homepage, seeing the signed-in state on the homepage and on a results page, and signing out again.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English device, iPhone.

Test account: sign in with the email in `ECOSIA_TEST_EMAIL` and the password in `ECOSIA_TEST_PASSWORD`. The account already exists on staging; never create one.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Check the signed-out homepage.
   Expected: The account button (`account_nav_button`), the seed counter (`seed_count_view`) and the default avatar (`user_avatar`) show at the top of the homepage.
2. Goal: Open the account sheet from the avatar.
   Hint: Tap the avatar (`user_avatar`).
   Expected: A card titled "Seeds symbolize your own impact" (`nudge_card_title`) shows with a description (`nudge_card_description`), a call-to-action button (`nudge_card_cta_button`) and a close button (`nudge_card_close_button`). A sign-in button for your impact (`account_impact_cta_button`) shows below it.
3. Goal: Start signing in.
   Hint: Tap `account_impact_cta_button`.
   Expected: The sign-in sheet opens, with "Sign in to your Ecosia account", "Continue with Google", "Continue with Apple", an "Email address" field and a Cancel (or Close) button.
4. Goal: Sign in with the test account's email and password.
   Hint: Type the email from `ECOSIA_TEST_EMAIL` into "Email address" and the password from `ECOSIA_TEST_PASSWORD` into "Password", then tap "Sign in". Never use "Continue with Google" or "Continue with Apple".
   Expected: The sheet closes and the account profile button (`account_profile_button`) shows: the app is signed in.
5. Goal: Open the profile page and close it.
   Hint: Tap `account_profile_button`. If a cookie notice appears on the page, tap "Reject non-essential". Close the page with `close_webview_modal_button`.
   Expected: The profile opens in a sheet and closes again, back on the homepage.
6. Goal: Search "test" and check that the results page knows you're signed in.
   Hint: Tap the homepage search field, type "test", submit with the keyboard's Go key. Then open the navigation menu at the top of the results page ("Show navigation menu").
   Expected: An Ecosia results page loads. Its navigation menu shows "Your Profile", meaning the website is signed in too. Close the menu with "Close navigation menu".
7. Goal: Go back to the homepage and check it's still signed in.
   Hint: Tap the toolbar's Back button.
   Expected: The homepage shows with its Customize button, the avatar (`user_avatar`) and the account button (`account_nav_button`).
8. Goal: Sign out.
   Hint: Tap `account_nav_button`, then the sign-out button (`account_sign_out_button`).
   Expected: The app is signed out: the sign-in button for your impact (`account_impact_cta_button`) shows again.

## Notes for automation
- The profile page and results pages are web content: read them from the screenshot or the web view's accessibility labels.
- Signing in can take a few seconds to register; wait for `account_profile_button` instead of a fixed delay.
- On an iPad the account sheet looks different; this test is for iPhone only.

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type the email or password anywhere else, and never create an account.
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple".
