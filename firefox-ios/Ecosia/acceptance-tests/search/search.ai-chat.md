---
id: bGM5cyUku1aPUkteXVD2
title: search.ai-chat
folder: iOS / Search
tags: search, upgrade, chc
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.ai-chat` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser), merged with `OmniboxTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Omnibox/`), part of the weekly iOS Critical Health Checks on BrowserStack. AI chat opens on Ecosia from the omnibox, signed out: from the AI chat suggestion while typing, and from the AI tools drawer's chat modes.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Open AI chat from a suggestion.
   Hint: Tap the homepage search field (`NTPSearchBarTextField`) and type "why do trees matter". Tap the AI chat row (`searchSuggestion_aiChat`).
   Expected: While typing, the suggestions include an AI chat row. Tapping it opens AI chat, not a results page: its URL is on Ecosia's search domain, under `/ai-chat`, and contains the question. Open a new tab afterwards.
2. Goal: Open and close the AI tools drawer.
   Hint: Tap the plus button in the homepage search field, then tap outside the drawer.
   Expected: The plus button shows and is enabled. The drawer opens titled "AI tools" and closes on the outside tap.
3. Goal: Check what the drawer offers a signed-out user.
   Hint: Open the drawer again.
   Expected: It lists the upload sources "Photos", "Camera" and "Files", the chat modes "Standard AI Chat", "Think longer", "Generate images", "Display sources" and "Learning", and a sign-in button. Close it with an outside tap.
4. Goal: Select a chat mode and remove it.
   Hint: Open the drawer and tap "Think longer". Then tap the chip that appears in the search field.
   Expected: The drawer closes and a "Think longer" chip shows in the search field. Tapping the chip removes it.
5. Goal: Search with a chat mode.
   Hint: Open the drawer, tap "Think longer", type "ecosia" in the search field and submit.
   Expected: AI chat opens, not a results page. Its URL is on Ecosia's search domain, under `/ai-chat`, and contains `origin=omnibox_app`, `q=ecosia` and `mode=think_longer`.

## Notes for automation
- AI chat is web content: read its URL from the address bar or the web view.
- The chat modes depend on the Unleash flag `chatModes`. If a build shows no chat modes in the drawer, stop at step 3 and report it rather than skipping the steps.
- Never pick a photo, take a picture or pick a file: uploads ask a signed-out user to sign in.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
