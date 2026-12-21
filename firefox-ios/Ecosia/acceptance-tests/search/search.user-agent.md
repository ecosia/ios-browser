---
id: HOSoARu3UHyILj4IgD25
title: search.user-agent
folder: iOS / Search
tags: search, upgrade
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.user-agent` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser), origin team report, 2026-12-02. The user agent a website actually receives matches main's, on iPhone and iPad, in mobile and desktop mode. Checks what `search.user-agent-pinned` can't: what WebKit sends on a device.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Open `https://httpbin.org/user-agent` and screenshot the string it returns (if the site is down, use any page that shows the request's user agent).
2. Switch to the desktop site from the page menu, reload, and screenshot the string again.
3. If an iPad simulator is available, repeat step 1 there; iPad uses the desktop user agent by default.

## Expected
Each string is the same as main's, apart from the app version, build number and iOS version in it, and the differences the target file lists in Intended changes. Any other difference fails. Desktop mode sends `Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/<the device's iOS major.minor> Safari/605.1.15` on every domain without an override, Google included (on an iOS 26.2 device that is `Version/26.2`). Any other Safari version, such as `Version/18.6`, is a bug and fails. What other domains get (PayPal, Google, ecosia.org and the webcompat overrides) can't be seen on httpbin: `search.user-agent-pinned` covers it.

## Notes for automation
- The plan compares this flow with a main build ("as main", "matches main"). A run here has one build: judge the steps against what they describe, and don't fail a step only because you can't compare it with main. Differences from main are found by MobileBoost's visual check against a main build's run.
- "Screenshot" in a step marks what to check there; take one where the step says so.
- Websites and Ecosia's results pages are web content: read them from the web view. Results and suggestions come from the live backend, so never expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
