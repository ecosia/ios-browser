---
id: HZel9GH2hmgQmfRABDww
title: chc.search
folder: Critical Health Checks
tags: chc
priority: P1
platforms: ios
---
Source: `SearchTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Search/`), part of the weekly iOS Critical Health Checks on BrowserStack. Searching from the address bar: suggestions, autocomplete, clearing, a typed search, opening a URL, and the Ecosia user agent.

App: Ecosia for iOS (beta build `com.ecosia.ecosiaapp.firefox`, staging backend), English, iPhone, signed out. Searches go to the staging site, `ecosia-staging.xyz`.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Get search suggestions.
   Hint: Tap the homepage search field and type "eb".
   Expected: Before typing, the field shows "Ask, search, browse…" with a search icon. After typing, the field shows a clear button and a list of search suggestions related to "eb", one of them containing "bay" (such as "ebay"). A fresh install shows no inline completion in the field; don't expect one.
2. Goal: Search with a suggestion.
   Hint: Tap the second search suggestion (the AI Chat row doesn't count).
   Expected: An Ecosia results page loads. Its URL is on `ecosia-staging.xyz`, contains the suggestion as the query and an `_sp` parameter holding a UUID, and doesn't contain "firstrun". The address bar shows the query, not the URL.
3. Goal: Search with the typed text.
   Hint: Go back to the homepage. Type "eb" in the search field and tap the suggestion that is just the typed text, "eb".
   Expected: A results page on `ecosia-staging.xyz` loads, and the address bar shows "eb".
4. Goal: Clear the address bar and search for "berlin".
   Hint: Tap the address bar, tap its clear button, type "berlin" and submit.
   Expected: After clearing, the address bar shows its placeholder ("Ask, search, browse…" or "Search or enter address"). Then a results page loads whose URL is on `ecosia-staging.xyz`, contains "berlin" and an `_sp` UUID, and doesn't contain "firstrun". The address bar shows "berlin".
5. Goal: Open a website by its address.
   Hint: Tap the address bar, clear it, type "ecosia.org" and submit.
   Expected: ecosia.org loads, the address bar shows "ecosia.org", and the page's reload button shows.
6. Goal: Check that Ecosia pages see the Ecosia user agent.
   Hint: Read `navigator.userAgent` in the web view, first on ecosia.org, then on a results page for "berlin".
   Expected: Both user agents contain the Ecosia token, like `(Ecosia ios@12.8.0.1234)`.

## Notes for automation
- Results pages and ecosia.org are web content: read them from the web view.
- Suggestions depend on the live search backend, so don't expect exact texts.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads and never sign in.
