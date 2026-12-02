# Run: 160.1, 2026-12-02, agent: Claude Opus 5.5, iPhone 13 mini iOS 26.5, de

**Upgrade build:** `upgrade/firefox` at `048a0756c3`, scheme `Ecosia`, Debug, built 2026-12-02 · **Main build:** `main` at `1f2efce9c8`, same scheme and configuration, built 2026-12-02.

**Purpose:** prove the `upgrade-test-run` skill (MOB-5333): re-run the five flows of [2026-11-30](2026-11-30-agent-iphone13mini-de.md) with one command, `prepare.sh 160.1 --from-run runs/160.1/2026-11-30-agent-iphone13mini-de.md --pairs 2`, then one subagent per area. Same upgrade code as 2026-11-30 (`upgrade/firefox` `048a0756c3`); main has four newer NTP and omnibox commits.

**How:** `upgrade-test-run` skill: 2 simulator pair(s) ("iPhone 13 mini upgrade-test-run de <n> upgrade|main"), one subagent per area. Evidence: `<flow id>[-<step>]-<build>.png`, kept outside git.

**Summary:** 5 agent flows run: 5 pass. Same results as 2026-11-30. `update-paths.settings` checked all eleven settings this time (2026-11-30: two), with the start screen set to "Letzter Tab", so an untouched default surviving the update (MOB-5307) wasn't checked again; the fresh-install default "nach vier Stunden" was (`settings.homepage-entry-points`). Noticed, not judged: the summary sheet's "Von Apple Intelligence zusammengefasst" pill shows an empty space where its icon should be (the `appleIntelligence` asset is in the catalog); "Leseansicht" in the page menu's Mehr and an "Ecosia als Standard festlegen" card in the homepage menu, both upgrade only; the protection label still reads "Schutzmaßnahmen".

106 flows: 89 agent · 14 automated · 3 human. Results: pass, fail, blocked, not run.

| Flow | Priority | Runner | Result | Note | Evidence |
| --- | --- | --- | --- | --- | --- |
| `accounts.sign-in` | p1 | agent | not run |  |  |
| `accounts.invisible-tab` | p1 | agent | not run |  |  |
| `accounts.web-session` | p1 | agent | not run |  |  |
| `accounts.sign-out` | p1 | agent | not run |  |  |
| `accounts.signed-out-header` | p2 | agent | not run |  |  |
| `ai-features.translate-icon` | p1 | agent | pass | Fresh install, en.wikipedia.org/wiki/Tree: address bar shows the globe translate button after load; tapping it translates the page to German (Baum) and the button shows the filled blue active translate icon, no empty space. Translations are an intended change (main has them off), so no main comparison. Also seen: after translating, a bar offers to translate pages automatically (Seiten automatisch übersetzen, wenn verfügbar? / Aktivieren), in German. | ai-features.translate-icon-before-upgrade.png, ai-features.translate-icon-after-upgrade.png |
| `ai-features.translate-page` | p1 | agent | not run |  |  |
| `ai-features.translation-speed` | p2 | human: translation speed and model download on a real device | not run |  |  |
| `ai-features.summarize-on-device` | p1 | agent | not run |  |  |
| `ai-features.summarize-hidden` | p1 | agent | not run |  |  |
| `ai-features.hub` | p1 | agent | not run |  |  |
| `ai-features.ai-free-searching` | p1 | agent | not run |  |  |
| `ai-features.flags` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `homepage.layout` | p1 | agent | not run |  |  |
| `homepage.impact-counter` | p1 | agent | not run |  |  |
| `homepage.rotating-titles` | p2 | agent | not run |  |  |
| `homepage.shortcuts` | p1 | agent | not run |  |  |
| `homepage.shortcuts-pin` | p1 | agent | not run |  |  |
| `homepage.customise` | p1 | agent | not run |  |  |
| `homepage.news-about` | p3 | agent | not run |  |  |
| `homepage.components-snapshot` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `integrations.acquisition-events` | p1 | agent | not run |  |  |
| `integrations.opt-out` | p1 | agent | not run |  |  |
| `integrations.unleash` | p2 | agent | not run |  |  |
| `integrations.singular` | p2 | agent | not run |  |  |
| `integrations.braze-push` | p2 | human: Braze push needs a real device and the Braze dashboard | not run |  |  |
| `integrations.no-mozilla-telemetry` | p1 | agent | not run |  |  |
| `l10n.german-sweep` | p1 | agent | not run |  |  |
| `l10n.firefox-branding` | p1 | agent | not run |  |  |
| `launch.welcome` | p1 | agent | not run |  |  |
| `launch.no-product-tour` | p2 | agent | not run |  |  |
| `launch.default-browser-after-searches` | p2 | agent | not run |  |  |
| `launch.start-at-home` | p2 | agent | not run |  |  |
| `launch.whats-new` | p3 | agent | not run |  |  |
| `launch.onboarding-snapshot` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `library.bookmarks` | p1 | agent | not run |  |  |
| `library.bookmarks-import-export` | p2 | agent | not run |  |  |
| `library.history` | p1 | agent | not run |  |  |
| `library.reading-list` | p2 | agent | not run |  |  |
| `library.reading-list-empty` | p3 | agent | not run |  |  |
| `library.downloads` | p2 | agent | not run |  |  |
| `menu.homepage-options` | p1 | agent | not run |  |  |
| `menu.page-options` | p1 | agent | pass | On en.wikipedia.org/wiki/Tree both menus show German page actions (Lesezeichen für Seite hinzufügen, Seite durchsuchen…, Desktop-Website, Mehr: Seiten-Zoom, Dunkelmodus, Zu Verknüpfungen hinzufügen, Als PDF speichern, Drucken, Teilen); the homepage menu has none on either build. Find in page highlighted 'trunk', the bookmark saved ('In „Lesezeichen“ gespeichert', row turns into 'Lesezeichen bearbeiten') and Desktop-Website loaded the desktop layout, same on both. Upgrade adds 'Seite zusammenfassen' (works: on-device Apple Intelligence summary, hidden on the desktop site) and 'Seite übersetzen' in Mehr: intended change (translations, on-device summaries). No Firefox account or Report Broken Site entry on either. Also seen: upgrade's Mehr also lists 'Leseansicht' (not on main, not in the intended list); menu protection pill reads 'Schutzmaßnahmen' with a green shield on upgrade vs 'Der Schutz ist aktiviert' on main; the summary sheet's 'Von Apple Intelligence zusammengefasst' pill has an empty space at its left where an icon seems missing; homepage menu on upgrade shows an 'Ecosia als Standard festlegen' card main doesn't; main's 'Als PDF speichern' row has no icon. | menu.page-options-menu-upgrade.png, menu.page-options-menu-main.png, menu.page-options-more-upgrade.png, menu.page-options-more-main.png, menu.page-options-find-upgrade.png, menu.page-options-find-main.png, menu.page-options-bookmark-upgrade.png, menu.page-options-bookmark-main.png, menu.page-options-desktop-upgrade.png, menu.page-options-desktop-main.png, menu.page-options-summarize-upgrade.png, menu.page-options-home-upgrade.png, menu.page-options-home-main.png |
| `menu.context-menu` | p2 | agent | not run |  |  |
| `no-internet.error-page` | p1 | agent | not run |  |  |
| `no-internet.recovery` | p2 | agent | not run |  |  |
| `no-internet.bad-host` | p2 | agent | not run |  |  |
| `passwords.add-manually` | p2 | agent | not run |  |  |
| `passwords.save-from-login` | p2 | agent | not run |  |  |
| `passwords.use-on-login` | p2 | agent | not run |  |  |
| `passwords.delete` | p3 | agent | not run |  |  |
| `payments.paypal` | p2 | agent | not run |  |  |
| `payments.bank-login` | p3 | agent | not run |  |  |
| `removed-features.no-entry-points` | p1 | agent | not run |  |  |
| `removed-features.lens-off` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.quick-answers-off` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.vpn-off` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.ad-blocker-off` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.nova-off` | p2 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.report-broken-site-off` | p2 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.privacy-dashboard-off` | p2 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.multi-day-onboarding-off` | p2 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.search-config-v3-off` | p1 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.reinstall-check-off` | p2 | automated | not run | Not run here; CI runs it on the PR. |  |
| `removed-features.wallpaper-sheet-off` | p2 | automated | not run | Not run here; CI runs it on the PR. |  |
| `search.default-engine` | p1 | agent | not run |  |  |
| `search.from-address-bar` | p1 | agent | not run |  |  |
| `search.suggestions` | p2 | agent | not run |  |  |
| `search.count-and-seeds` | p1 | agent | not run |  |  |
| `search.ai-chat` | p2 | agent | not run |  |  |
| `search.cookies-native-to-web` | p1 | agent | not run |  |  |
| `search.cookies-web-to-native` | p1 | agent | not run |  |  |
| `search.events` | p2 | agent | not run |  |  |
| `settings.structure` | p1 | agent | pass | Settings top to bottom on both: same sections (banner, Suchen, Anpassung, Allgemein, Datenschutz, Hilfe, Über) and same rows in the same order; upgrade adds Seitenzusammenfassungen and Übersetzung (Ein) under Allgemein (intended: translations and page summaries) and switch rows use caption-size detail text (intended FXIOS-17242). No Firefox Account, Suggest, VPN, ad blocker, Nova or Firefox wording. Standardbrowser, Suchen, Suchgebiet, Sichere Suche, Homepage, Adressleiste each open the same screen as main and back returns to settings. Also seen: Homepage settings lacks Geschichten on upgrade (intended MOB-5282); its footers use 'Sie' on both builds. | settings.structure-1-upgrade.png, settings.structure-1-main.png, settings.structure-2a-upgrade.png, settings.structure-2a-main.png, settings.structure-2b-upgrade.png, settings.structure-2b-main.png, settings.structure-2c-upgrade.png, settings.structure-2c-main.png, settings.structure-3-adressleiste-upgrade.png, settings.structure-3-adressleiste-main.png |
| `settings.detail-font` | p1 | agent | not run |  |  |
| `settings.homepage-entry-points` | p1 | agent | pass | Upgrade opens the same 'Startseite' screen from Settings → Homepage and from the homepage pencil (ntp_customize_button): Startbildschirm (Startseite / Letzter Tab / nach vier Stunden), then Verknüpfungen and Klimawirkung, no Geschichten (intended MOB-5282 item 4: one screen from every entry point). Main differs by entry point (pencil opens a short 'Homepage' screen with only Verknüpfungen and Klimawirkung; Settings has Geschichten too), which the upgrade means to change. Back from the pencil screen goes to Einstellungen on both. Long-pressing the impact counter offers nothing on either build; long-pressing the seed counter opens the account sheet on both, no settings entry. Also seen: the footers use 'Sie' ('Entscheiden Sie', 'Wählen Sie') on both builds. | settings.homepage-entry-points-1-upgrade.png, settings.homepage-entry-points-1-main.png, settings.homepage-entry-points-2-upgrade.png, settings.homepage-entry-points-2-main.png |
| `settings.help-center-locale` | p1 | agent | not run |  |  |
| `settings.preference-keys` | p1 | agent | not run |  |  |
| `settings.default-browser-card` | p2 | agent | not run |  |  |
| `tabs.tray` | p1 | agent | not run |  |  |
| `tabs.close-and-undo` | p2 | agent | not run |  |  |
| `tabs.private-anonymous` | p1 | agent | not run |  |  |
| `tabs.close-private-setting` | p2 | agent | not run |  |  |
| `theme.dark-light` | p1 | agent | not run |  |  |
| `theme.main-screens` | p1 | agent | not run |  |  |
| `theme.icons` | p2 | agent | not run |  |  |
| `toolbar.layout` | p1 | agent | not run |  |  |
| `toolbar.search-term-on-results` | p1 | agent | not run |  |  |
| `toolbar.swipe-to-tab-tray` | p1 | agent | not run |  |  |
| `toolbar.swipe-between-tabs` | p2 | agent | not run |  |  |
| `toolbar.position` | p1 | agent | not run |  |  |
| `toolbar.share-and-reload` | p2 | agent | not run |  |  |
| `toolbar.collapse-on-scroll` | p2 | agent | not run |  |  |
| `tracking-protection.panel` | p1 | agent | not run |  |  |
| `tracking-protection.settings` | p1 | agent | not run |  |  |
| `tracking-protection.ecosia-ads` | p1 | agent | not run |  |  |
| `update-paths.browsing-data` | p1 | agent | not run |  |  |
| `update-paths.settings` | p1 | agent | pass | On main changed search engine to Bing, Suchgebiet to Frankreich, Sichere Suche to Streng, Overviews off, Suche ohne KI on, address bar Oben (+ toolbar button Startseite), Startbildschirm Letzter Tab (+ Klimawirkung off), theme Dunkel, Tracking-Schutz Streng, Private Tabs schließen on, Nutzungsdaten senden off; after installing the upgrade over it every value is unchanged (Ecosia-only rows checked after switching back from Bing to Ecosia, which hides them). Upgrade's settings add Seitenzusammenfassungen and Übersetzung (Ein), Homepage has no Geschichten switch and switch rows use caption-size detail text: intended changes. Also seen: on upgrade the Overviews row sits below Übersetzung, apart from Suche ohne KI, and keeps body-size detail text; the summaries/translation rows sit in SUCHEN with Ecosia and in ALLGEMEIN with Bing; the homepage toolbar's middle button shows a clock icon with Startseite chosen; the main build's Datenschutz row in Settings opened a page with a cookie banner (declined). | update-paths.settings-before-main.png, update-paths.settings-search-before-main.png, update-paths.settings-privacy-before-main.png, update-paths.settings-addressbar-before-main.png, update-paths.settings-homepage-before-main.png, update-paths.settings-theme-before-main.png, update-paths.settings-after-upgrade.png, update-paths.settings-search-after-upgrade.png, update-paths.settings-privacy-after-upgrade.png, update-paths.settings-addressbar-after-upgrade.png, update-paths.settings-homepage-after-upgrade.png, update-paths.settings-theme-after-upgrade.png, update-paths.settings-home-after-upgrade.png |
| `update-paths.account-and-impact` | p1 | agent | not run |  |  |
| `update-paths.app-store` | p1 | human: App Store update to a TestFlight build needs a real device | not run |  |  |
| `widgets.search-quick-action` | p1 | agent | not run |  |  |
| `widgets.gallery` | p2 | agent | not run |  |  |
| `target.settings-switch-rows` | p1 | agent | not run |  |  |
| `target.videos-inline` | p2 | agent | not run |  |  |
| `target.iphone-duo` | p2 | agent | not run |  |  |
| `target.qa-round-mob-5282` | p1 | agent | not run |  |  |
