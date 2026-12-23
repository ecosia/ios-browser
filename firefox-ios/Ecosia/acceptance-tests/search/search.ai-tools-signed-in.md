---
id: OlciCJXcqYePRAMYOnaI
title: search.ai-tools-signed-in
folder: iOS / Search
tags: search, chc, beta-only
priority: P1
platforms: ios
---
Source: `OmniboxTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Omnibox/`), part of the weekly iOS Critical Health Checks on BrowserStack. The AI tools drawer for a signed-in user: it opens from the omnibox without asking to sign in, a chat mode can be selected and removed, and searching with one opens AI chat in that mode. `search.ai-chat` covers the signed-out user. The photo and camera uploads are switched off in the BrowserStack check and aren't part of this test.

App: Ecosia for iOS, iPhone, English. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

Test account: sign in with the email in `ECOSIA_TEST_EMAIL` and the password in `ECOSIA_TEST_PASSWORD`. The account exists on staging only, so this test runs on the beta build; never create an account.

## Start state
Fresh install, signed out.
{{onboarding}}
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
{{dismiss-dialogs}}
0.3. Goal: Sign in with the test account.
   Hint: Tap the avatar (`user_avatar`), wait for the account sheet, tap `account_impact_cta_button`, wait for the sign-in sheet, then type the email from `ECOSIA_TEST_EMAIL` into "Email address" and the password from `ECOSIA_TEST_PASSWORD` into "Password" and tap "Sign in". Never use "Continue with Google" or "Continue with Apple". Close any sheet shown after signing in.
   Expected: The account profile button (`account_profile_button`) shows on the homepage.

## Steps
1. Goal: Open and close the AI tools drawer.
   Hint: Tap the plus button in the homepage search field, then tap outside the drawer.
   Expected: The plus button shows and is enabled. The drawer opens titled "AI tools" and closes on the outside tap.
2. Goal: Check what the drawer offers a signed-in user.
   Hint: Open the drawer again.
   Expected: It lists the upload sources "Photos", "Camera" and "Files", and the chat modes "Standard AI Chat", "Think longer", "Generate images", "Display sources" and "Learning". It has no sign-in button. Close it with an outside tap.
3. Goal: Select a chat mode and remove it.
   Hint: Open the drawer and tap "Think longer". Then tap the chip that appears in the search field.
   Expected: The drawer closes and a "Think longer" chip shows in the search field. Tapping the chip removes it.
4. Goal: Search with a chat mode.
   Hint: Open the drawer, tap "Think longer", type "ecosia" in the search field and submit.
   Expected: AI chat opens, not a results page. Its URL is on Ecosia's search domain, under `/ai-chat`, and contains `origin=omnibox_app`, `q=ecosia` and `mode=think_longer`.

## Notes for automation
- Signing in can take a few seconds; wait for `account_profile_button`. Tapping through the account or sign-in sheet before it has settled fails with "Something went wrong. Please sign in again."
- AI chat is web content: read its URL from the address bar or the web view.
- The chat modes depend on the Unleash flag `chatModes`. If a build shows no chat modes in the drawer, stop at step 2 and report it rather than skipping the steps.

## Guardrails
- Sign in only with `ECOSIA_TEST_EMAIL` and `ECOSIA_TEST_PASSWORD`. Never type them anywhere else, and never create an account.
- Never pick a photo, take a picture or pick a file.
{{cookies}}
- Never tap ads, "Continue with Google" or "Continue with Apple".
