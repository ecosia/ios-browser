# Run: 160.1, 2026-11-30, agent: Claude Opus 5.5, iPhone 13 mini iOS 26.5, de

**Upgrade build:** `dc-mob-5044-agentic-test-plan` at `4cc8ddf11e` (`upgrade/firefox` `048a0756c3`, with MOB-5307, MOB-5308/MOB-5282 and MOB-5309 merged, plus this plan), scheme `Ecosia`, Debug · **Main build:** `main` at `1a451ec5c3`, same scheme and configuration, built the same day.

**Purpose:** re-run the five flows that failed on [2026-11-26](2026-11-26-agent-iphone13mini-de.md), after the fixes for MOB-5307, MOB-5308 and MOB-5309 landed. Same simulators and locale as that run; `update-paths.settings` installed main fresh, then the upgrade over it.

**Summary:** 5 agent flows re-run, 5 pass. The start screen stays "Homepage after four hours" on a fresh install and after the update; the translate button shows its active icon; the "Seite zusammenfassen" row has its icon; Settings → Homepage and the homepage pencil open the same screen. Still seen, not judged: the "Seiten automatisch übersetzen?" bar stays on screen after translating, and the menu's protection label reads "Schutzmaßnahmen". Every other flow: not run here; see the 2026-11-26 run.

106 flows: 89 agent · 14 automated · 3 human. Results: pass, fail, blocked, not run.

| Flow | Priority | Runner | Result | Note | Evidence |
| --- | --- | --- | --- | --- | --- |
| `accounts.sign-in` | p1 | agent | not run |  |  |
| `accounts.invisible-tab` | p1 | agent | not run |  |  |
| `accounts.web-session` | p1 | agent | not run |  |  |
| `accounts.sign-out` | p1 | agent | not run |  |  |
| `accounts.signed-out-header` | p2 | agent | not run |  |  |
| `ai-features.translate-icon` | p1 | agent | pass | Globe before translating; after translating (en.wikipedia.org/wiki/Tree → "Baum") the button shows the blue active icon. Fixed by MOB-5308 (MOB-5282 item 1). | ai-features.translate-icon-{before,translated}-upgrade.png |
| `ai-features.translate-page` | p1 | agent | not run |  |  |
| `ai-features.translation-speed` | p2 | human: translation speed and model download on a real device | not run |  |  |
| `ai-features.summarize-on-device` | p1 | agent | not run |  |  |
| `ai-features.summarize-hidden` | p1 | agent | not run |  |  |
| `ai-features.hub` | p1 | agent | not run |  |  |
| `ai-features.ai-free-searching` | p1 | agent | not run |  |  |
| `ai-features.flags` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `homepage.layout` | p1 | agent | not run |  |  |
| `homepage.impact-counter` | p1 | agent | not run |  |  |
| `homepage.rotating-titles` | p2 | agent | not run |  |  |
| `homepage.shortcuts` | p1 | agent | not run |  |  |
| `homepage.shortcuts-pin` | p1 | agent | not run |  |  |
| `homepage.customise` | p1 | agent | not run |  |  |
| `homepage.news-about` | p3 | agent | not run |  |  |
| `homepage.components-snapshot` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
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
| `launch.onboarding-snapshot` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `library.bookmarks` | p1 | agent | not run |  |  |
| `library.bookmarks-import-export` | p2 | agent | not run |  |  |
| `library.history` | p1 | agent | not run |  |  |
| `library.reading-list` | p2 | agent | not run |  |  |
| `library.reading-list-empty` | p3 | agent | not run |  |  |
| `library.downloads` | p2 | agent | not run |  |  |
| `menu.homepage-options` | p1 | agent | not run |  |  |
| `menu.page-options` | p1 | agent | pass | Every row has an icon, "Seite zusammenfassen" included (MOB-5309). Find in page ("baum": 1 von 6), add bookmark ("In „Lesezeichen“ gespeichert") and desktop site work. Protection chip still reads "Schutzmaßnahmen". | menu.page-options-{upgrade,find-upgrade,bookmark-upgrade,desktop-upgrade}.png |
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
| `removed-features.lens-off` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.quick-answers-off` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.vpn-off` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.ad-blocker-off` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.nova-off` | p2 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.report-broken-site-off` | p2 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.privacy-dashboard-off` | p2 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.multi-day-onboarding-off` | p2 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.search-config-v3-off` | p1 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.reinstall-check-off` | p2 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `removed-features.wallpaper-sheet-off` | p2 | automated | not run | Not re-run here; CI runs it on the PR. |  |
| `search.default-engine` | p1 | agent | not run |  |  |
| `search.from-address-bar` | p1 | agent | not run |  |  |
| `search.suggestions` | p2 | agent | not run |  |  |
| `search.count-and-seeds` | p1 | agent | not run |  |  |
| `search.ai-chat` | p2 | agent | not run |  |  |
| `search.cookies-native-to-web` | p1 | agent | not run |  |  |
| `search.cookies-web-to-native` | p1 | agent | not run |  |  |
| `search.events` | p2 | agent | not run |  |  |
| `settings.structure` | p1 | agent | pass | Fresh install: start screen defaults to "Startseite nach vier Stunden Inaktivität", as on main (MOB-5307). Suchen and Anpassung sections match main; the lower sections were compared row by row on 2026-11-26 and not again. | settings.structure-upgrade.png, settings.homepage-entry-points-pencil-upgrade.png |
| `settings.detail-font` | p1 | agent | not run |  |  |
| `settings.homepage-entry-points` | p1 | agent | pass | Pencil and Settings → Homepage open the same "Startseite" screen (start screen, shortcuts, climate impact). On main the pencil opens a smaller "Homepage" screen, so this is MOB-5282 item 4 fixed. The "Geschichten" switch is gone (intended, MOB-5282). | settings.homepage-entry-points-{pencil-upgrade,pencil-main,settings-main}.png |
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
| `update-paths.settings` | p1 | agent | pass | Main fresh install, safe search set to Streng, "Geschichten" off, start screen left at its default; then the upgrade installed over it. Safe search still Streng; start screen still "nach vier Stunden" (MOB-5307). "Geschichten" can't be checked: the upgrade no longer shows it. | update-paths.settings-{before-main,startscreen-before-main,homepage-before-main,after-upgrade,startscreen-after-upgrade}.png |
| `update-paths.account-and-impact` | p1 | agent | not run |  |  |
| `update-paths.app-store` | p1 | human: App Store update to a TestFlight build needs a real device | not run |  |  |
| `widgets.search-quick-action` | p1 | agent | not run |  |  |
| `widgets.gallery` | p2 | agent | not run |  |  |
| `target.settings-switch-rows` | p1 | agent | not run |  |  |
| `target.videos-inline` | p2 | agent | not run |  |  |
| `target.iphone-duo` | p2 | agent | not run |  |  |
| `target.qa-round-mob-5282` | p1 | agent | not run |  |  |
