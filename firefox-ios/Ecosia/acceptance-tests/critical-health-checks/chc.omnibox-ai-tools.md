---
id: bGM5cyUku1aPUkteXVD2
title: chc.omnibox-ai-tools
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `OmniboxTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Omnibox/`), part of the weekly iOS Critical Health Checks on BrowserStack (iOS 16 setup only). The omnibox's plus button opens the AI tools drawer for a signed-in user, a chat mode can be selected and removed, and searching with a chat mode opens AI chat with that mode. The photo and camera uploads are switched off in the BrowserStack check and aren't part of this test.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone. The AI tools are account-gated and depend on the `chatModes` and `fileUpload` flags, which are on for staging.

Test account: sign in with the email in `ECOSIA_TEST_EMAIL` and the password in `ECOSIA_TEST_PASSWORD`. The account already exists on staging; never create one.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.
0.3. Goal: Sign in with the test account.
   Hint: Tap the avatar (`user_avatar`), wait for the account sheet, tap `account_impact_cta_button`, wait for the sign-in sheet, then type the email from `ECOSIA_TEST_EMAIL` into "Email address" and the password from `ECOSIA_TEST_PASSWORD` into "Password" and tap "Sign in". Close any sheet shown after signing in.
   Expected: The account profile button (`account_profile_button`) shows on the homepage.

## Steps
1. Goal: Open and close the AI tools drawer.
   Hint: Tap the plus button in the homepage search field, then tap outside the drawer.
   Expected: The plus button shows and is enabled. The drawer opens titled "AI tools", and closes on the outside tap.
2. Goal: Check what the drawer offers.
   Hint: Open the drawer again.
   Expected: It lists the upload sources "Photos", "Camera" and "Files", and the chat modes "Standard AI Chat", "Think longer", "Generate images", "Display sources" and "Learning". It has no sign-in button, because the user is signed in. Close it with an outside tap.
3. Goal: Select a chat mode and remove it.
   Hint: Open the drawer and tap "Think longer". Then tap the chip that appears in the search field.
   Expected: The drawer closes and a "Think longer" chip shows in the search field. Tapping the chip removes it.
4. Goal: Search with a chat mode.
   Hint: Open the drawer, tap "Think longer", type "ecosia" in the search field and submit.
   Expected: AI chat opens, not a results page. Its URL is on `ecosia-staging.xyz`, under `/ai-chat`, and contains `origin=omnibox_app`, `q=ecosia` and `mode=think_longer`.
5. Goal: Leave a clean homepage.
   Hint: Open a new tab from the toolbar.
   Expected: The homepage shows.

## Notes for automation
- Signing in can take a few seconds; wait for `account_profile_button`. Tapping through the account or sign-in sheet before it has settled fails with "Something went wrong. Please sign in again."
- AI chat is web content: read its URL from the address bar or the web view.

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type them anywhere else, and never create an account.
- Never pick a photo, take a picture or pick a file.
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, "Continue with Google" or "Continue with Apple".
