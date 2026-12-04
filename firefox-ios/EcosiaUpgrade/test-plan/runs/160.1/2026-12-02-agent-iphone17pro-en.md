# Run: 160.1, 2026-12-02, agent: Claude Opus 5.5, iPhone 17 Pro and iPad Air 11-inch (M2) iOS 26.5, en

**Upgrade build:** `dc-mob-5044-agentic-test-plan` at `4cc8ddf11e` (`upgrade/firefox` `048a0756c3`, unchanged since, plus the plan; without MOB-5355), scheme `Ecosia`, Debug · **Main build:** `main` at `1a451ec5c3` (no user agent change on `main` since, up to `e8ae73fa9f`), same scheme and configuration. Both builds report app version 12.7.1, build 1.

**Purpose:** run `target.user-agent`, added after a teammate noticed the upgrade's user agent didn't match main. Fresh install of each build on its own simulator; strings read from `https://httpbin.org/user-agent`.

**Summary:** 1 agent flow run: fail, on the Google override only. Every string the echo page shows is the expected one: the mobile user agent is identical to main's, and desktop mode and iPad differ only by `Version/26.4` (main `Version/18.6`), an intended change. Google domains in desktop mode still get upstream's user agent on this build (read from the code: a page can't show another domain's user agent); MOB-5355 ([#1481](https://github.com/ecosia/ios-browser/pull/1481)) fixes it, checked there with `UserAgentTests` and on both simulators. Every other flow: not run.

107 flows: 90 agent · 14 automated · 3 human. Results: pass, fail, blocked, not run.

| Flow | Priority | Runner | Result | Note | Evidence |
| --- | --- | --- | --- | --- | --- |
| `accounts.sign-in` | p1 | agent | not run |  |  |
| `accounts.invisible-tab` | p1 | agent | not run |  |  |
| `accounts.web-session` | p1 | agent | not run |  |  |
| `accounts.sign-out` | p1 | agent | not run |  |  |
| `accounts.signed-out-header` | p2 | agent | not run |  |  |
| `ai-features.translate-icon` | p1 | agent | not run |  |  |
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
| `update-paths.account-and-impact` | p1 | agent | not run |  |  |
| `update-paths.app-store` | p1 | human: App Store update to a TestFlight build needs a real device | not run |  |  |
| `widgets.search-quick-action` | p1 | agent | not run |  |  |
| `widgets.gallery` | p2 | agent | not run |  |  |
| `target.settings-switch-rows` | p1 | agent | not run |  |  |
| `target.videos-inline` | p2 | agent | not run |  |  |
| `target.iphone-duo` | p2 | agent | not run |  |  |
| `target.qa-round-mob-5282` | p1 | agent | not run |  |  |
| `target.user-agent` | p1 | agent | fail | Mobile (iPhone): both `Mozilla/5.0 (iPhone; CPU iPhone OS 26_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.5 Mobile/15E148 Safari/604.1 (Ecosia ios@12.7.1.1)`, identical. Desktop Site on (iPhone) and iPad default: both `Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.4 Safari/605.1.15` on the upgrade, `Version/18.6` on main: intended. Fails on Google: in desktop mode `getUserAgent(domain:platform:)` returns `googleDesktopUserAgent` (`FxiOS/`, `Version/18.6`) on this build; MOB-5355 (#1481) sends Ecosia's desktop user agent instead. | target.user-agent-{iphone-mobile,iphone-desktop,ipad}-{upgrade,main}.png |
