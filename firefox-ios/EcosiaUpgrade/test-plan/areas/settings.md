# Settings

Covers:
- `firefox-ios/Client/Frontend/Settings/Main/AppSettingsTableViewController.swift`
- `firefox-ios/Client/Ecosia/Extensions/AppSettingsTableViewController+Ecosia.swift`
- `firefox-ios/Client/Ecosia/Extensions/PrefsKeys+Ecosia.swift`
- `firefox-ios/Client/Coordinators/SettingsCoordinator.swift`
- `firefox-ios/Client/Frontend/Settings/HomepageSettings/HomePageSettingViewController.swift`
- `firefox-ios/Client/Ecosia/Settings/`

```mermaid
flowchart LR
  settings[Settings]
  settings --> settings.structure
  settings --> settings.detail-font
  settings --> settings.homepage-entry-points
  settings --> settings.help-center-locale
  settings --> settings.preference-keys
  settings --> settings.default-browser-card
```

## settings.structure
p1 · automated: SettingsUITests/testStructure

The settings screen has Ecosia's sections and rows, in production's order, and nothing from Firefox that Ecosia hides.

**Setup:** fresh install · de

1. CI opens Settings from the main menu and reads every row's accessibility identifier, top to bottom.
2. It opens each row in the Search and Customization sections that leads to a screen, and goes back.

**Expect:** the test passes: the rows are exactly the expected list, in order (rows behind a remote flag or a device capability may be missing), no text says "Firefox", and every row opens a screen that back leaves. A new row, from Firefox or Ecosia, fails it until the list is updated.

## settings.detail-font
p1 · origin MOB-5282 item 3

Detail values on the right of settings rows (for example the search engine, "Automatisch") use the same font size as production.

**Setup:** fresh install · de · compare with main

1. Open Settings. Screenshot the first screen.
2. Open Search, screenshot; open Customization rows with a value on the right, screenshot.

**Expect:** detail text has the same size and colour as main; no row's detail is visibly smaller. Upstream 159.1 made it caption-size (FXIOS-17151); 160.0's FXIOS-17242 limits that to switch rows.

## settings.homepage-entry-points
p1 · origin MOB-5282 item 4 · automated: SettingsUITests/testHomepageEntryPoints

Homepage settings are the same screen from every entry point.

**Setup:** fresh install · de

1. CI opens Settings, then Homepage, and reads the rows.
2. It does the same from the homepage's customise button (`ntp_customize_button`).

**Expect:** the test passes: both entry points show the same rows in the same order. The "Customise homepage" button at the end of the homepage only shows once the homepage has more sections than a fresh install's, and opens the same screen (`openNTPCustomizationSettings`).

## settings.help-center-locale
p1 · origin MOB-5282 item 6

Help links open Ecosia's Help Center in the device language.

**Setup:** fresh install · de

1. Open Settings, then the Help Center (or "Hilfe") row.
2. Screenshot the page that opens, including the address bar.

**Expect:** the Help Center page is German (URL with the `de` locale or a German page); not the English one.

## settings.preference-keys
p1 · origin Confluence Firefox Upgrades step 6.4

Settings that Ecosia stores under Firefox's preference keys keep working after upstream changed or renamed keys.

**Setup:** existing · en

1. Toggle each switch in Settings (search suggestions, AI overviews `Settings.aiOverviews.switch`, AI-free searching `Settings.aiFreeSearching.switch`, close private tabs, start at home and the others present).
2. Kill the app (swipe it away in the app switcher), launch it again, open Settings.

**Expect:** every switch kept its value after the relaunch, and its effect applies (for example search suggestions stop appearing when turned off).

## settings.default-browser-card
p2

The default-browser nudge card in settings shows and hides like production.

**Setup:** fresh install · en · compare with main

1. Open Settings. Screenshot the top.
2. If a default-browser card is shown, dismiss it, leave Settings and open it again.

**Expect:** the card appears on the same condition as main and stays dismissed after dismissing it.
