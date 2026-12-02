# Main menu

Covers:
- `firefox-ios/Client/Frontend/Browser/MainMenu/`
- `firefox-ios/Client/Ecosia/UI/PageAction/`

```mermaid
flowchart LR
  menu[Main menu]
  menu --> menu.homepage-options
  menu --> menu.page-options
  menu --> menu.context-menu
```

## menu.homepage-options
p1 · origin 147 board "App menu options"

The main menu on the homepage has Ecosia's options and each opens the right screen.

**Setup:** fresh install · de · compare with main

1. On the homepage, open the main menu (`…` in the toolbar). Screenshot every page of it.
2. Open each option once and go back.

**Expect:** the same options as main in the same order, German labels, icons on every row; each option opens its screen (bookmarks, history, downloads, reading list, settings, help).

## menu.page-options
p1 · origin 147 board "Reviewed Context Menu" · automated: MainMenuUITests/testPageOptions

On a website the menu adapts to the page.

**Setup:** fresh install · de

1. CI opens the main menu on the homepage, then on a local test page, and expands "More".
2. It checks that every row shows an icon or a value such as "Aus" (a missing image asset leaves the row's image view empty, MOB-5309).
3. It requests the desktop site, bookmarks the page and uses find in page (`FindInPage.searchField`).

**Expect:** the test passes: page actions appear only on a website, no Firefox-only entries (Sign in, Report Broken Site, What's New) and no "Firefox" wording, every row has an icon, and the desktop site, bookmark and find in page work.

## menu.context-menu
p2 · origin 160.1 FXIOS-14918

Long-pressing a link shows the link menu with "Open in Private Tab".

**Setup:** existing · en

1. On a Wikipedia page, long-press a link. Screenshot.
2. Choose "Open in Private Tab".

**Expect:** the menu has open in new tab, open in private tab, copy, share; the link opens in a private tab.
