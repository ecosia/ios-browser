---
id: DBI7FyIeaUcPeWE5kCms
title: accounts.invisible-tab
folder: iOS / Accounts
tags: accounts, upgrade, beta-only
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `accounts.invisible-tab` in `firefox-ios/EcosiaUpgrade/test-plan/areas/accounts.md` (ecosia/ios-browser). The tab the app uses to sign in stays invisible: it never shows in the tab tray or the tab count.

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
1. Goal: Check the tabs right after signing in.
   Hint: Open the tab tray (`TabToolbar.tabsButton`).
   Expected: The tray shows one tab, the homepage, and the toolbar's tab counter shows 1: no sign-in or login tab.
2. Goal: Check again after a relaunch.
   Hint: Close the tray, kill the app, launch it again, open the tab tray.
   Expected: Still one tab and a tab count of 1, and the app is still signed in (`account_profile_button` on the homepage).

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type them anywhere else, and never create an account.
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple".
