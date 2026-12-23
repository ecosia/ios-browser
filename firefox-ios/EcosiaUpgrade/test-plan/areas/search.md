# Search

Search engine, search from every entry point, search counting, AI search modes, settings shared with ecosia.org through cookies, and the user agent websites receive.

Covers:
- `firefox-ios/Client/Ecosia/Search/`
- `firefox-ios/Ecosia/Search/`
- `firefox-ios/Client/Ecosia/Extensions/SearchViewController+Ecosia.swift`
- `firefox-ios/Client/Ecosia/Extensions/BrowserViewController+EcosiaNavigationHandling.swift`
- `firefox-ios/Client/Frontend/Browser/SearchEngines/`
- `firefox-ios/Client/Frontend/Browser/Search/`
- `firefox-ios/Client/Ecosia/Web/`
- `BrowserKit/Sources/Shared/UserAgent.swift`

```mermaid
flowchart LR
  search[Search]
  search --> search.default-engine
  search --> search.from-address-bar
  search --> search.suggestions
  search --> search.count-and-seeds
  search --> search.ai-chat
  search --> search.cookies-native-to-web
  search --> search.cookies-web-to-native
  search --> search.events
  search --> search.user-agent-pinned
  search --> search.user-agent
```

## search.default-engine
p1

Ecosia is the default search engine and the engine picker lists Ecosia's providers.

**Setup:** fresh install · de · compare with main

1. Settings → Search → default search engine (`Settings.Search.defaultSearchEngine`). Screenshot.
2. Go back without changing it.

**Expect:** Ecosia is selected; the list matches main. Firefox's search config v3 must not change the default (inventory 160.1).

## search.from-address-bar
p1

Searching from the homepage search bar and from the address bar opens Ecosia's results.

**Setup:** fresh install · de

1. From the homepage search bar, search "Bäume pflanzen". Screenshot.
2. From the address bar on a website, search "trees". Screenshot.

**Expect:** both open `ecosia.org/search` results in the same tab, in German for the first.

## search.suggestions
p2

Search suggestions appear while typing and can be turned off.

**Setup:** fresh install · en

1. Type "tree" in the address bar. Screenshot the suggestions (`searchSuggestion` rows, the AI chat row `searchSuggestion_aiChat` if present).
2. Turn off search suggestions in Settings and type again.

**Expect:** suggestions from Ecosia appear and tapping one searches it; none after turning them off. No Firefox Suggest results.

## search.count-and-seeds
p1 · origin 147 board "Cookies → Search count"

Searches are counted: the seed counter in the header grows.

**Setup:** fresh install · en

1. Screenshot the seed counter (`seed_count_view`) on the homepage.
2. Search three different terms, return to a new tab. Screenshot.

**Expect:** the counter went up after the searches (by the same rule as main).

## search.ai-chat
p2

AI search modes open from the omnibox when available.

**Setup:** fresh install · en · compare with main

1. Focus the address bar, type a question, check for the AI chat suggestion or mode switch. Screenshot.
2. Choose it.

**Expect:** the same entry points as main; the chat opens on Ecosia. With AI-free searching on, none.

## search.cookies-native-to-web
p1 · origin template board "Cookies → infos synced between web and native"

Settings changed in the app reach ecosia.org: search region, safe search, AI overviews.

**Setup:** fresh install · en

1. In the app's Settings, change search region, safe search, and AI overviews.
2. Search "test", open ecosia.org's settings page in the same app. Screenshot.

**Expect:** the web settings show the values chosen in the app.

## search.cookies-web-to-native
p1 · origin template board "Cookies → infos synced between web and native"

Settings changed on ecosia.org reach the app: search region, safe search, autocomplete, cookie consent, search count.

**Setup:** fresh install · en

1. On ecosia.org's settings page inside the app, change region, safe search and autocomplete, and answer the cookie consent.
2. Open the app's Settings. Screenshot.

**Expect:** the app's Settings show the web values; the consent isn't asked again in the app.

## search.events
p2 · origin 147 board "Tracking → Acquisition events → Search"

Search events reach analytics.

**Setup:** fresh install · en

1. Launch with Snowplow Micro (`xcrun simctl launch <udid> com.ecosia.ecosiaapp USE_SNOWPLOW_MICRO_INSTANCE` (`LaunchArguments.UseSnowplowMicroInstance`), Snowplow Micro running locally).
2. Search twice.

**Expect:** search events appear in Snowplow Micro with the same schema as main. If Snowplow Micro isn't available, mark blocked.

## search.user-agent-pinned
p1 · origin team report, 2026-12-02 · automated: UserAgentTests

The user agent strings websites receive are pinned, with every per-domain override, so an upstream merge that changes one fails CI. Ecosia search, Google and sites that check the user agent then keep treating the app like production.

**Setup:** existing · en

1. CI runs the test.

**Expect:** it passes. When an upgrade fails a pin, decide with the team whether the difference is intended: if it is, list it in the target file's Intended changes and update the pin in `UserAgentTests`; if not, fix `UserAgent.swift`.

## search.user-agent
p1 · origin team report, 2026-12-02

The user agent a website actually receives matches main's, on iPhone and iPad, in mobile and desktop mode. Checks what `search.user-agent-pinned` can't: what WebKit sends on a device.

**Setup:** fresh install · en · compare with main

1. Open `https://httpbin.org/user-agent` and screenshot the string it returns (if the site is down, use any page that shows the request's user agent).
2. Switch to the desktop site from the page menu, reload, and screenshot the string again.
3. If an iPad simulator is available, repeat step 1 there; iPad uses the desktop user agent by default.

**Expect:** each string is the same as main's, apart from the app version, build number and iOS version in it, and the differences the target file lists in Intended changes. Any other difference fails. Desktop mode sends `Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/<the device's iOS major.minor> Safari/605.1.15` on every domain without an override, Google included (on an iOS 26.2 device that is `Version/26.2`). A fixed version fails (MOB-5474). What other domains get (PayPal, Google, ecosia.org and the webcompat overrides) can't be seen on httpbin: `search.user-agent-pinned` covers it.
