# Run: 160.1, 2026-12-02, agent: Claude Opus 5.5, iPhone 13 mini iOS 26.5, de

**Upgrade build:** `upgrade/firefox` at `048a0756c3`, scheme `Ecosia`, Debug, built 2026-12-02 · **Main build:** `main` at `e8ae73fa9f`, same scheme and configuration, built 2026-12-02.

**Signed-in flows:** scheme `EcosiaBeta`, BetaDebug (staging), same commits: upgrade at `048a0756c3` built 2026-12-02, main at `e8ae73fa9f` built 2026-12-02. Test account from the runner's password store (AGENT.md §5).

**Purpose:** First run of the signed-in flows on EcosiaBeta builds (staging), MOB-5333; accounts.signed-out-header runs on Ecosia beside them.

**How:** `upgrade-test-run` skill: 2 simulator pair(s) ("iPhone 13 mini upgrade-test-run de <n> upgrade|main"), one subagent per area. Evidence: `<flow id>[-<step>]-<build>.png`, kept outside git.

**Summary:** 6 agent flows run: 1 pass · 5 blocked. Both beta builds open the same Ecosia sign-in page on login.ecosia-staging.xyz; signing in was blocked because the test account isn't in this Mac's Keychain yet. Even with it, simctl pbcopy doesn't reach the simulator on Xcode 27.2 (AGENT.md §5).

106 flows: 89 agent · 14 automated · 3 human. Results: pass, fail, blocked, not run.

| Flow | Priority | Runner | Result | Note | Evidence |
| --- | --- | --- | --- | --- | --- |
| `accounts.sign-in` | p1 | agent | blocked | Blocked at sign-in: account.sh: no Keychain item "ecosia-upgrade-test-run: iOS QA staging 1" (the user adds it: security add-generic-password -s "ecosia-upgrade-test-run: iOS QA staging 1" -a <email> -w). Checked up to there on both beta builds (fresh install, onboarding skipped with Vielleicht später): the account button (account_nav_button) opens the same guest sheet (Gastbenutzer*in, Level 1, seeds card, Anmelden) on upgrade-beta and main-beta, and Anmelden opens Ecosia's sign-in page on login.ecosia-staging.xyz on both, identical. Avatar, seed count and extra-tab checks after sign-in not run. | accounts.sign-in-account-upgrade.png, accounts.sign-in-account-main.png, accounts.sign-in-login-upgrade.png, accounts.sign-in-login-main.png |
| `accounts.invisible-tab` | p1 | agent | blocked | Blocked: needs the signed-in test account "iOS QA staging 1"; account.sh: no Keychain item "ecosia-upgrade-test-run: iOS QA staging 1" (the user adds it: security add-generic-password -s "ecosia-upgrade-test-run: iOS QA staging 1" -a <email> -w). Not run on either build. |  |
| `accounts.web-session` | p1 | agent | blocked | Blocked: needs the signed-in test account "iOS QA staging 1"; account.sh: no Keychain item "ecosia-upgrade-test-run: iOS QA staging 1" (the user adds it: security add-generic-password -s "ecosia-upgrade-test-run: iOS QA staging 1" -a <email> -w). Not run on either build. |  |
| `accounts.sign-out` | p1 | agent | blocked | Blocked: needs the signed-in test account "iOS QA staging 1"; account.sh: no Keychain item "ecosia-upgrade-test-run: iOS QA staging 1" (the user adds it: security add-generic-password -s "ecosia-upgrade-test-run: iOS QA staging 1" -a <email> -w). Not run on either build. |  |
| `accounts.signed-out-header` | p2 | agent | pass | Header matches main after a fresh install: pencil left, seed pill with 1 seed and the default avatar right. The account sheet matches main: Gastbenutzer*in, Level 1 - Öko-Enthusiast*in ring, the Samen card (Mehr über Samen erfahren) and Anmelden, all German. Also seen: the toolbar history button uses the refreshed Acorn icon on upgrade (intended change); main shows it with a highlighted background. | accounts.signed-out-header-header-upgrade.png, accounts.signed-out-header-header-main.png, accounts.signed-out-header-sheet-upgrade.png, accounts.signed-out-header-sheet-main.png |
| `ai-features.translate-icon` | p1 | agent | not run |  |  |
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
| `menu.page-options` | p1 | agent | not run |  |  |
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
| `settings.structure` | p1 | agent | not run |  |  |
| `settings.detail-font` | p1 | agent | not run |  |  |
| `settings.homepage-entry-points` | p1 | agent | not run |  |  |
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
| `update-paths.settings` | p1 | agent | not run |  |  |
| `update-paths.account-and-impact` | p1 | agent | blocked | Blocked: needs the signed-in test account "iOS QA staging 1"; account.sh: no Keychain item "ecosia-upgrade-test-run: iOS QA staging 1" (the user adds it: security add-generic-password -s "ecosia-upgrade-test-run: iOS QA staging 1" -a <email> -w). Not run on either build. |  |
| `update-paths.app-store` | p1 | human: App Store update to a TestFlight build needs a real device | not run |  |  |
| `widgets.search-quick-action` | p1 | agent | not run |  |  |
| `widgets.gallery` | p2 | agent | not run |  |  |
| `target.settings-switch-rows` | p1 | agent | not run |  |  |
| `target.videos-inline` | p2 | agent | not run |  |  |
| `target.iphone-duo` | p2 | agent | not run |  |  |
| `target.qa-round-mob-5282` | p1 | agent | not run |  |  |
