# Exploration 01: Focused chat by hiding the browser chrome

Source: [Answer experience on mobile](https://ecosia.atlassian.net/wiki/spaces/MOB/pages/5103321093/Answer+experience+on+mobile), the "AI Chat" mockup: its own view, no top bar, no app navigation.
Terms: [GLOSSARY.md](../GLOSSARY.md).
Base: `upgrade/firefox` (Firefox 162.0). This is a throwaway prototype branch that is never merged to `main`.

## Question this answers

What is AI Chat like with the browser chrome hidden, how much screen does the conversation win (KR1: 45% today, target above 70%), and what does it cost to keep working through Firefox upgrades? This answers option 2 of the Confluence engineering question ("change Firefox").

## Decisions

| # | Decision |
| --- | --- |
| Q1 | Throwaway prototype. Firefox core may be patched freely, but every touched core file is recorded. |
| Q2 | Hide both the address toolbar and the navigation toolbar. |
| Q3 | AI Chat stays a page in the current tab. Making it its own native screen is a later exploration. |
| Q4 | AI Chat means the configured Ecosia host plus an `/ai-chat` path. Reuse `URL.isEcosiaAIChat`. |
| Q5 | Ways out: swipe back, plus a temporary native "×". |
| Q6 | Production AI Chat, no `core` changes, no dev environment. |
| Q7 | A debug-settings picker, "Answer experience variant", with Off (default), Hide bars, and Hide bars + page patch. |
| Q9, Q15, Q16 | Animated. The bars slide out and fade (top up, bottom down) over about 0.25s, as scroll-to-hide moves them, once the AI Chat page commits. Reversed on leaving. |
| Q10 | The page stays inside the safe area. The status-bar and home-indicator strips use the page's background colour. |
| Q11 | "×" goes back to the last page that isn't AI Chat, or shows the new tab page in the same tab if there is none. |
| Q12 | In focused chat, scroll-to-hide, the reader-mode bar and the zoom bar are off. Swipe back and forward stay on. |
| Q13 | Aimed at iPhone portrait. iPad hides its top bar too and is checked only for "nothing breaks". |
| Q14 | Judged by side-by-side screenshots and measured KR1, plus the list of touched core files. |
| Q17, Q18 | The page patch is its own variant. It is a style injected at document start into the main frame of Ecosia pages, only when the variant is on. It hides `[data-test-id="main-header-content"]` only on `/ai-chat` paths. |
| Q19 | "×" sits top-left in "Hide bars" (over the web logo, away from the web menu) and top-right with the page patch, as in the mockup. Revised while building: the page patch also moves chat history to the left (see Findings). |
| Q20 | "×" stays visible while the keyboard is up. |

## Plan

Code references are as of `upgrade/firefox` at `c0c38c4fb0`, relative to `firefox-ios/`.

1. **Variant picker.** Add the "Answer experience variant" setting to Ecosia's debug settings (`Client/Ecosia/Settings/EcosiaDebugSettings.swift`, registered in `AppSettingsTableViewController+Ecosia.swift`), stored locally, default Off.
2. **Focused-chat state.** Add one Ecosia-owned check: "the selected tab shows AI Chat and a variant is on". Re-evaluate it from `updateUIForReaderHomeStateForTab` (`BrowserViewController.swift:2876`). That is reached on commit, on URL changes inside the page (the URL observer, `handleURL`) and on tab switch.
3. **Hide the address toolbar.** Extend `ecosiaUpdateAddressToolbarVisibility` (`Client/Ecosia/Extensions/BrowserViewController+Ecosia.swift:455`). It is Ecosia-owned and already holds the "hide the address toolbar on the NTP" rule, which replaced `shouldHideAddressToolbar()` in Firefox 162.
4. **Hide the navigation toolbar.** Every place that decides whether it shows must know about focused chat, or a rotation or scroll will bring it back:
   - `navigationToolbarContainer.isHidden` in the trait-collection update (`BrowserViewController.swift:894-898`)
   - `updateBlurViews` (:760)
   - the bottom toolbar height (:2003)
   - the keyboard spacer in `adjustBottomSearchBarForKeyboard` (:1957)
5. **Animation.** Animate the bars' offset and alpha, then set them hidden. This uses the same look as `LegacyTabScrollController.hideToolbars` / `showToolbars`, but not that controller's state.
6. **Turn off what brings the bars back.** Skip `scrollController.showToolbars` in focused chat (:2878 and the other callers), stop scroll-to-hide in `LegacyTabScrollController.handlePan`, and keep the reader-mode and zoom bars away. `tabScrollRefactorFeature` defaults to off, so only the legacy controller needs gating. Record it if that changes.
7. **Safe area.** Keep `contentContainer` within the safe area, and paint the status-bar and home-indicator strips in the page's background colour.
8. **Native "×".** A floating button over the content: top-left for Hide bars, top-right for the page patch, shown only in focused chat, and visible while the keyboard is up. It goes back through the tab's history to the newest entry that isn't AI Chat, or loads the new tab page.
9. **Page patch.** A `WKUserScript` at document start in the main frame, added only when its variant is on. It adds a `<style>` that hides `[data-test-id="main-header-content"]` when `location.pathname` starts with `/ai-chat`. The page's CSP allows inline styles, and injected user scripts aren't subject to it.
10. **Findings.** Fill in the section below.

All edits follow the Ecosia commenting conventions in `Ecosia/Ecosia.docc/agents/ARCHITECTURE.md`.

## Out of scope

Edge-to-edge layout, a smooth transition from the entry point, AI Chat as its own screen, a dev or local Ecosia host, and a web-to-native bridge.

## Findings

Built and checked on 2026-12-15 against production AI Chat. Setup: iPhone 17 simulator, iOS 26.5, dark appearance, `Ecosia` scheme (Debug), `upgrade/firefox` at `c0c38c4fb0` plus this change. Prompt for every variant: "How do trees help fight climate change?".

### Conversation share of the screen (KR1)

Measured as the height of the message area (from below the last header to the top of the chat input), over the full screen height (1568 px).

| Variant | Message area | Share | Screenshot |
| --- | --- | --- | --- |
| Off | 414–1140 px | **46%** (Confluence baseline: 45%) | [01-off.png](screenshots/01-off.png) |
| Hide bars | 414–1396 px | **63%** | [02-hide-bars.png](screenshots/02-hide-bars.png) |
| Hide bars + page patch | 199–1396 px | **76%** (target: above 70%) | [03-page-patch.png](screenshots/03-page-patch.png) |

Hiding the native bars wins about 17 points. Removing AI Chat's own header wins another 13. Hiding the native bars alone doesn't reach the target: the web header is about half of the problem.

### Transition and jumping

- **Enter** ([04-enter-transition-frames.png](screenshots/04-enter-transition-frames.png), 50 ms per frame):
  - The bars leave within about 150 ms of the page committing.
  - One blank, dark frame shows between the new tab page and AI Chat drawing.
  - While fading out, the navigation toolbar briefly swaps its buttons from the new-tab-page set to the web-page set (the "‹ ›+" frame). The toolbar reconfigures for the new URL in the same moment we hide it.
- **After the animation, the page's bottom spacing was wrong, now fixed.**
  - On a fresh load in focused chat, the chat input sits at 1428 px. After animating into focused chat, it sat at 1489 px, nearly on the home indicator ([05-after-animation-input-low.png](screenshots/05-after-animation-input-low.png)). WKWebView doesn't re-apply its bottom safe-area inset when the web view grows under the home indicator mid-animation.
  - Fixed by adding a page-coloured spacer the height of the home indicator area at the bottom of the bar stack in focused chat. The web view now always ends at the safe area, and the input sits at 1428 px both ways ([06-after-animation-fixed.png](screenshots/06-after-animation-fixed.png)).
- **Keyboard**: with bars hidden, focusing the input scrolls the whole page up (the web header goes off-screen). About 50–70 pt of empty space remains between the input and the keyboard ([02-hide-bars-keyboard.png](screenshots/02-hide-bars-keyboard.png), [07-page-patch-keyboard.png](screenshots/07-page-patch-keyboard.png)). The browser's keyboard spacer still assumes a toolbar above the keyboard. This is the "content jumps when the keyboard appears" problem from Supporting goal #2, and hiding the bars doesn't solve it.
- **Scrolling** a long answer leaves the bars hidden, so the scroll-to-hide gate works.

### The native "×" and the page patch

- **"×" behaviour:** it goes back to the new tab page, as planned. On a restored tab the navigation takes over half a second, so the button looks unresponsive for a moment.
- **"×" visibility:** its background (the theme's `layerSurfaceLow`) hardly stands out against AI Chat's dark page. Only the glyph shows.
- **Position in "Hide bars":** top-left sits next to the centred web logo and covers nothing.
- **Position with the page patch (the Q19 assumption didn't hold):** once the site header is hidden, AI Chat's own chat toolbar (new chat on the left, chat history on the right) moves to the top. The top-right "×" then covered the history button ([03a-page-patch-close-over-history.png](screenshots/03a-page-patch-close-over-history.png)).
  - The page patch now also moves history to the left, next to new chat. That matches the mockup ("history on the left, close on the right"), see [03b-page-patch-empty.png](screenshots/03b-page-patch-empty.png).
  - That rule relies on class names (`.mobile__header`, `.mobile__header-end`), not test IDs, so it's more fragile than the header rule.
- **Variant switching:** the page patch applies only to web views created after the variant changes. Switching it on needs a relaunch or a new tab.

### What users lose in focused chat

- **Tabs and tab switching:** the only way out is the "×" or swiping back.
- **The app menu:** settings, bookmarks, history and downloads.
- **The address field:** there's no way to edit the URL or search from AI Chat.
- **Sign-in and the seed counter**, once the page patch hides the web header.

### Cost to keep working through Firefox upgrades

Firefox core files touched, each with an `// Ecosia:` marker:

| File | Change |
| --- | --- |
| `Client/Frontend/Browser/BrowserViewController/Views/BrowserViewController.swift` | 3 edits, +11 lines: navigation toolbar condition in the trait-collection update; hook in `updateURLBarDisplayURL`; no keyboard spacer in focused chat (`adjustBottomSearchBarForKeyboard`, story 3) |
| `Client/Frontend/Browser/TabScrollController/LegacyTabScrollController.swift` | 1 edit, +3 lines: no scroll-to-hide in focused chat |
| `Client/Frontend/TabContentsScripts/UserScriptManager.swift` | 1 edit, +2 lines: add the page patch |
| `Client/Application/QuickActions.swift` | 1 edit, +2 lines: `ShortcutType.newAIChat` (story 7) |
| `Client/Coordinators/Router/DeeplinkInput.swift` | 1 edit, +2 lines: `Shortcut.newAIChat` (story 7) |
| `Client/Coordinators/Router/RouteBuilder.swift` | 1 edit, +3 lines: route for the "New AI chat" quick action (story 7) |

Everything else is Ecosia-owned:
- `Client/Ecosia/Extensions/BrowserViewController+FocusedChat.swift`
- `Ecosia/AIChat/AnswerExperienceVariant.swift`
- the debug settings: the variant picker, and the readout and warm-up switches (stories 8 and 10)
- the warm-up hooks in `BrowserViewController+Omnibox.swift`, the `quickaction_app` origin in `URLProvider`, and two strings in `Ecosia.strings`
- one condition in `ecosiaUpdateAddressToolbarVisibility` (which also starts focused chat when an AI Chat load replaces the new tab page), and one in `ecosiaHomepageStatusBarStyle`

The core edits are small, but they sit in the files Firefox changes most. Firefox 162 alone removed `shouldHideAddressToolbar()`. Two risks matter more than the size of the edits:
- If Firefox's tab-scroll refactor (`tabScrollRefactorFeature`) is turned on, the scroll gate needs adding to `TabScrollHandler` as well.
- Any new code that sets `navigationToolbarContainer.isHidden` will bring the bar back in focused chat.

### Answers for the Confluence engineering questions (iOS)

- **Best approach to hide the browser navigation:** changing Firefox (option 2) works, with a small footprint of 3 core files and about 10 lines.
  - The hard part isn't hiding the bars; it's what the web view does afterwards: safe-area insets, the keyboard spacer and the toolbar reconfiguring mid-fade.
  - Hiding the native bars alone gets to 63%. Reaching the above-70% target also needs AI Chat's own header to change in `core`.
- **Smooth transition:** not solved by this step.
  - The enter transition is fast but shows a blank frame and a toolbar flicker. The web view's bottom inset also needed a native fix to stay stable after the animation.
  - These point to the next exploration: AI Chat as its own screen, or a web-to-native bridge that lets the page tell the app when it's ready.

## Follow-up: stories 1, 2, 3 and 9

Built on 17 Dec 2026 in a separate branch on top of this one, from the user stories for the next steps. Checked in the Firebase build the same day: works as described.

| Story | Change |
| --- | --- |
| 1. No bars on the way in | Focused chat follows the selected web view's URL, which changes as soon as an AI Chat load starts, instead of waiting for the page to commit. Entering is instant; leaving still slides the bars back. |
| 2. No white flash | While focused chat waits for AI Chat to load, the web view is transparent over the theme's background, and the strips use that colour. They take the page's colour once it has loaded. |
| 3. Input on the keyboard | No keyboard spacer in focused chat, so WebKit places the chat input, as Firefox already does on Google's AI page (FXIOS-15487). |
| 9. Page patch applies at once | Switching the page patch on or off re-injects every tab's user scripts and reloads only open AI Chat pages. The "×" moves to match. |

## Follow-up: stories 4, 5, 6, 7, 8 and 10

Built on 17 Dec 2026 on the same branch. Not yet checked on a device: findings follow from the Firebase build.

| Story | Change |
| --- | --- |
| 4. Close button | A solid circle in whichever theme text colour stands out more against the page, so it keeps 3:1 or more in either theme, even when AI Chat and the app use different ones. 44 pt tap area; it dims while pressed, and the bars come back as soon as it's tapped. A swipe from the leading edge does the same when the web view has no page to go back to; otherwise WebKit's own back swipe runs. VoiceOver label "Close AI Chat" in `Ecosia.strings`. |
| 5. "…" menu | A native button on the inner side of the ×, so neither covers AI Chat's menu. It offers Tabs, New tab, Search and Menu, all with existing translated strings. Search brings the bars back with the address ready to type; cancelling returns to focused chat, as does dismissing the menu. |
| 6. One motion in and out | A still picture of the screen being left covers the window while focused chat starts or ends underneath. Once the next page has drawn, the chat slides up over the picture in 0.3 s, or slides down off it on the way out. With Reduce Motion it crossfades. Only page loads in the same tab are carried; tab switches, variant changes and search stay instant. |
| 7. "New AI chat" quick action | A dynamic quick action, first after New Tab and New Private Tab, only while a variant is on. It opens AI Chat with `origin=quickaction_app` in a new tab, or switches to a tab already showing that exact URL. Sparkle icon from the app's assets. |
| 8. Debug readout | Debug switch "Focused chat readout", off by default. It shows the web view's share of the screen's height and the last 5 times from the AI Chat load starting (the tap) to WebKit's first draw, newest first. |
| 10. Warm-up while typing | With a variant on, focusing the NTP omnibox creates one web view, never on screen and never a tab. It uses the tab's data store and loads only a local page with a preconnect hint to the Ecosia host, so no request is sent and nothing reaches tabs or history. It's released when typing ends. Openings within 60 s of a warm-up show a "w" in the readout; debug switch "Focused chat warm-up" (on by default) turns it off, to time openings both ways. |

After the first device check (17 Dec 2026):
- **"…" menu icons:** Tabs and Search showed black in dark mode while New tab and Menu were white. All four are now template images, so they take the menu's text colour.
- **Pill turned square** after a press or the menu: glass ignores the layer's corner radius, and only looked round until the glass was reshaped. The capsule is now the view's `cornerConfiguration`, which iOS 26 keeps through those changes.
- **Search left the "…" menu**, on product's call: the menu has Tabs, New tab and Menu.
- **No white flash on search either:** a search in dark mode still flashed white, for the same reason as AI Chat did: Firefox keeps the web view opaque, and an opaque WebKit view is white until the page draws. Story 2's fix now covers Ecosia results pages (web, images, news, videos): see-through over the theme's background while loading, opaque again once loaded. Other sites keep WebKit's white, since most of them are white. Behind the variant like the rest; for everyone it would be a production change.
- **Glass pill:** the × and the "…" now share one Liquid Glass pill, × first, as in Christian's mockup, instead of two white circles. Each button is a 44 pt target. The glass follows the page, not the app: light glass with dark symbols on a light page, dark glass with light symbols on a dark one. It still sits top-left in Hide bars and top-right with the page patch. Before iOS 26 it's a blur. The mockup's new chat button stays with the web page, which already has one.

Calls made along the way:
- **First draw** comes from WebKit's private `_webView:renderingProgressDidChange:` callback (first visually non-empty layout). Fine for this demo build, not for the App Store. If it doesn't fire, the transition falls back to the end of the load and a time cap (2 s in, 0.6 s out), and the readout shows dashes instead of times.
- **New origin value** `quickaction_app`: the web team needs to know before testers use the quick action.
- **Quick action routing** needed one case each in three core files, listed above.
- **Unit test fix:** focused chat set itself up on the browser view the first time a tab changed, which loaded that view early in tests and broke a Firefox dispatch-count test, on this branch and on the prototype's. It now waits for the view to be loaded.

Still to check on a device:
- the "…" in Hide bars covers none of AI Chat's header controls (layout to review with Yann);
- the readout shows times, which means the first-draw callback fires;
- opening times with the warm-up on and off;
- screenshots in dark and light mode, and nothing broken on iPad.
