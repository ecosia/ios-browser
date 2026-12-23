---
id: 1YqY8OPtC0jxDqhxf31R
title: search.events
folder: iOS / Search
tags: search, upgrade, manual
priority: P2
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.events` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser), origin 147 board "Tracking → Acquisition events → Search". Search events reach analytics.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Launch with Snowplow Micro (`xcrun simctl launch <udid> com.ecosia.ecosiaapp USE_SNOWPLOW_MICRO_INSTANCE` (`LaunchArguments.UseSnowplowMicroInstance`), Snowplow Micro running locally).
2. Search twice.

## Expected
Search events appear in Snowplow Micro with the same schema as main. If Snowplow Micro isn't available, mark blocked.

## Notes for automation
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
