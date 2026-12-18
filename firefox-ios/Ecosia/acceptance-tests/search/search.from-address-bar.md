---
id: A6tcC8YSwVjkUCJS2sZO
title: search.from-address-bar
folder: iOS / Search
tags: search, upgrade, chc, smoke
priority: P1
platforms: ios
---
Source: Ecosia's Firefox upgrade test plan, flow `search.from-address-bar` in `firefox-ios/EcosiaUpgrade/test-plan/areas/search.md` (ecosia/ios-browser), merged with `SearchTest` in ecosia/mobile-acceptance-testing (`src/test/java/Ecosia/Mobile/IOSTests/Search/`), part of the weekly iOS Critical Health Checks on BrowserStack. Searching from the homepage search field and the address bar opens Ecosia's results in the same tab: by typed text, by a suggestion, and from a website; typing an address opens the site; Ecosia pages see the Ecosia user agent.

App: Ecosia for iOS, iPhone, English, signed out. The run's build decides the backend: the production build (`com.ecosia.ecosiaapp`) searches on `www.ecosia.org`, the beta build (`com.ecosia.ecosiaapp.firefox`) on `www.ecosia-staging.xyz`. Wherever a step says "Ecosia's search domain", expect the one of the build under test.

## Start state
Fresh install, signed out.
0.1. Goal: Get past the first-run onboarding.
   Hint: Dismiss the notification permission prompt with "Don't Allow"; on the welcome screen tap "Maybe later" (never "Sign in"); skip any further tour screens.
   Expected: The welcome screen shows on first launch. Afterwards the Ecosia homepage shows with its search field "Ask, search, browse…" and nothing covering it.
0.2. Goal: Dismiss every dialog or tooltip over the app, now and whenever one appears later, with its negative option ("Not now", "Maybe later", "No thanks", close), except the ones the steps below ask for.

## Steps
1. Goal: Get search suggestions.
   Hint: Tap the homepage search field (`NTPSearchBarTextField`) and type "eb".
   Expected: Before typing, the field shows "Ask, search, browse…" with a search icon. After typing, the field shows a clear button and a list of search suggestions related to "eb", one of them containing "bay" (such as "ebay"). A fresh install shows no inline completion in the field; don't expect one.
2. Goal: Search with a suggestion.
   Hint: Tap the second search suggestion (the AI Chat row doesn't count). If the cookie consent sheet appears, tap "Reject non-essential".
   Expected: An Ecosia results page loads. Its URL is on Ecosia's search domain, contains the suggestion as the query and an `_sp` parameter holding a UUID, and doesn't contain "firstrun". The address bar (`AddressToolbar.address`) shows the query, not the URL. The tab count is still 1.
3. Goal: Search with the typed text.
   Hint: Go back to the homepage. Type "eb" in the search field and tap the suggestion that is just the typed text, "eb".
   Expected: A results page on Ecosia's search domain loads, and the address bar shows "eb".
4. Goal: Clear the address bar and search for "berlin".
   Hint: Tap the address bar, tap its clear button, type "berlin" and submit.
   Expected: After clearing, the address bar shows its placeholder ("Ask, search, browse…" or "Search or enter address"). Then a results page loads whose URL is on Ecosia's search domain, contains "berlin" and an `_sp` UUID, and doesn't contain "firstrun". The address bar shows "berlin".
5. Goal: Open a website by its address.
   Hint: Tap the address bar, clear it, type "wikipedia.org" and submit.
   Expected: The Wikipedia portal loads, the address bar shows "wikipedia.org", the page's reload button shows, and the tab count is still 1.
6. Goal: Search "trees" from the address bar on Wikipedia.
   Expected: An Ecosia results page for "trees" loads in the same tab: the address bar reads "trees", the tab count is still 1, and Back returns to Wikipedia.
7. Goal: Check that Ecosia pages see the Ecosia user agent.
   Hint: Read `navigator.userAgent` in the web view on the "trees" results page, then open ecosia.org from the address bar and read it there.
   Expected: Both user agents contain the Ecosia token, like `(Ecosia ios@12.8.0.1234)`.

## Notes for automation
- The homepage has no address bar: Ecosia's homepage search field (`NTPSearchBarTextField`) takes its place. `AddressToolbar.address` exists only on a page.
- Results pages and websites are web content: read them from the web view. Suggestions and results come from the live backend, so never expect exact texts or result titles.

## Guardrails
- Cookie notices: "Reject non-essential", never "Accept all".
- Never tap ads, never sign in and never create an account.
