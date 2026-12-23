# Acceptance tests

The specs of our MobileBoost Platform tests, one file per test. These files are the source of truth: `sync.py` pushes them to MobileBoost, where an agent writes and runs the test code. Change a spec here, in a PR, and not in the MobileBoost dashboard. The next push would overwrite a dashboard edit.

One spec per scenario, wherever it came from: the Firefox upgrade test plan (`EcosiaUpgrade/test-plan`, on `upgrade/firefox`) or the BrowserStack suites in [ecosia/mobile-acceptance-testing](https://github.com/ecosia/mobile-acceptance-testing). Where both cover the same thing, one spec covers every step of both, is named after the upgrade flow, and says both sources in its first line.

## Categories

A category is a tag, so one test can be in several. Every test has at least one.

| Tag | What | Runs | Build |
| --- | --- | --- | --- |
| `upgrade` | the full suite: the upgrade test plan's agent flows, except the widget flows (see CI) and three `target.*` flows | by hand, on a chosen ref (for example `upgrade/firefox`) | beta or production |
| `chc` | the Critical Health Checks | weekly, Tuesdays 22:00 UTC, on the newest Firebase build of `main` | beta, on a real iPhone |
| `smoke` | a few tests across the app | by hand, or from CI | beta |

Two more tags change what a run selects:

- **`beta-only`:** needs the staging backend, because it signs in with a test account and those exist on staging only. A production build leaves it out.
- **`manual`:** MobileBoost can't run it yet (network inspection, a local analytics collector, third-party payment pages, Apple Intelligence). The spec stays here; no run selects it.

Every test also has its area as a tag (`search`, `tabs`, …), which a run can select too.

```
acceptance-tests/
  README.md
  sync.py               check, diff, push, pull, env
  shared/               text several specs use
  sync.test.py          python3 -I firefox-ios/Ecosia/acceptance-tests/sync.test.py
  <area>/<title>.md     one spec per test, in the upgrade plan's areas
```

## Spec files

```markdown
---
id: A6tcC8YSwVjkUCJS2sZO
title: search.from-address-bar
folder: iOS / Search
tags: search, upgrade, chc, smoke
priority: P1
platforms: ios
---
Source: … (the spec MobileBoost writes the test from, in Markdown)
```

- **`id`:** the MobileBoost test id, always set (see New tests).
- **`title`:** the test's name on MobileBoost, and also the file's name. A test tagged `upgrade` is named after its flow in the upgrade test plan (`areas/`, or `targets/` for `target.*`), and `check` fails if no flow has that name. The plan is only on the Firefox upgrade branch: elsewhere, `UPGRADE_TEST_PLAN_REF=ecosia/upgrade/firefox sync.py check` reads it from that ref, and without either `check` skips this rule.
- **`folder`:** `iOS / <Area>`. `push` creates any folder that's missing.
- **`tags`:** what runs select on: a category, the area, and `beta-only` or `manual` where they apply (see Categories).
- **`priority`:** P0 to P3, optional. Upgrade flows keep the plan's priority.
- **`platforms`:** restricts the test to these platforms. Leave it empty to run on every platform.
- **`locale`:** optional, for example `de`: the app runs in that language and region (launch arguments `-AppleLanguages (de)` and `-AppleLocale de_DE`). The upgrade plan's German flows set it. The device itself stays English, so system screens are English.
- **`start-on-older-version`:** `yes` for a flow that updates the app (`update from main` in the plan): every run installs the previous upload of the app first and installs the build under test over it at the step that says "Update the app". Upload a build of `main` right before such a run, so "previous" is main.
- **Body:** the spec. `{{name}}` stands for the text in `shared/<name>.txt`: `push` fills it in and `pull` turns it back, so a change to the onboarding is one edit. It changes every spec that uses it, and MobileBoost writes all their test code again. Changing a spec makes MobileBoost write the test code again, unless you push with `--no-generate`. Changing the title, tags or folder doesn't.

## New tests

`sync.py` can't create a test: MobileBoost's `POST /tests` is its older no-code endpoint and refuses a Platform test. So:

1. Create the test with MobileBoost's MCP tool `platform_create_test`: the title, a placeholder description and `autoGenerate: false`.
2. Put its id into the new spec file. `check` fails without one, so a spec can't merge without its test.
3. Merge. `push` sends the spec and the other fields, and MobileBoost writes the test code.

## Commands

```bash
python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py check
```

Validates the files offline, with no key needed.

```bash
MOBILEBOOST_API_KEY=mb_live_… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py diff
```

Shows where MobileBoost differs from the files. Add `--exit-code` to make it fail when something differs.

```bash
MOBILEBOOST_API_KEY=mb_live_… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py push
```

Updates the tests to match the files. It never creates a test (see New tests) and never deletes a test: `diff` lists any test that exists only on MobileBoost, so you can bring it into the repo with `pull` or delete it by hand.

```bash
MOBILEBOOST_API_KEY=mb_live_… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py pull
```

Writes every test under `iOS` to files, overwriting the local copies. Use it to import tests created in the dashboard, then review the diff before committing.

```bash
MOBILEBOOST_API_KEY=mb_live_… ECOSIA_TEST_PASSWORD=… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py env ECOSIA_TEST_PASSWORD
```

Copies each named environment variable to the MobileBoost variable of the same name, creating it or replacing its value. A spec names a credential by its variable, for example `ECOSIA_TEST_EMAIL`; the test reads it from MobileBoost. Nothing is copied when one of the names isn't set, and no value is printed.

```bash
python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py select --tags chc --build production
```

Prints the ids of the tests a run of these tags selects, comma-separated, leaving out `manual` tests and, with `--build production`, `beta-only` ones. `--generated-only` also asks MobileBoost (so it needs `MOBILEBOOST_API_KEY`) and leaves out tests without generated code. The run workflow uses it.

```bash
MOBILEBOOST_API_KEY=mb_live_… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py latest-build source=firebase branch=main
```

Prints the id of the newest iOS build whose upload metadata has all of these values. The scheduled run uses it.

## CI

[`.github/workflows/acceptance_tests.yml`](../../../.github/workflows/acceptance_tests.yml):

- **Pull requests** that touch this folder or the test plan's areas run `check` and `sync.test.py`.
- **A merge into `main`** that touches this folder first copies the test credentials to MobileBoost with `env`: `ECOSIA_TEST_EMAIL` (repository variable) and `ECOSIA_TEST_PASSWORD` (secret). Then it runs `push` with the `MOBILEBOOST_API_KEY` repository secret. After changing a credential in GitHub, run the workflow by hand on `main` (Actions → Acceptance Tests → Run workflow) to copy it again. Only `main` pushes, so other branches never overwrite its specs on MobileBoost.

[`.github/workflows/acceptance_test_run.yml`](../../../.github/workflows/acceptance_test_run.yml) runs the tests on MobileBoost. It builds with [`build_for_mobileboost`](../../../.github/actions/build_for_mobileboost/action.yml), like the PR Test Agent. Start it by hand (Actions → Acceptance Test Run → Run workflow), for example:

```bash
gh workflow run acceptance_test_run.yml -f tags=upgrade -f ref=upgrade/firefox -f build=beta
```

- **Inputs:** `tags` (default `smoke`; `none` for only `test-ids`, or just the upload) and `test-ids` choose the tests; `build` is `beta` or `production`; `ref` is the branch, tag or commit to build (default the run's own); `version` relabels the build (default the ref's own version); `build-id` runs a build already on MobileBoost instead of building one.
- **Which tests:** always the specs of the workflow's own ref, through `sync.py select`, whatever ref it builds. So `upgrade/firefox` needs neither this workflow nor the specs.
- **Update-path tests** (`start-on-older-version`) start from a build with a lower version. MobileBoost doesn't document which one it picks, so upload a `main` build whose version is the highest below the upgrade's, for example `main` as 12.8.1 and `upgrade/firefox` as 13.0.0.
- **Builds:** the iOS Simulator, scheme `Ecosia`, arm64. `beta` is configuration `Testing` (bundle id `com.ecosia.ecosiaapp.firefox`, staging backend from the `STAGING_XCCONFIG` secret). `production` is configuration `Release` (bundle id `com.ecosia.ecosiaapp`, production backend), and needs the `PRODUCTION_XCCONFIG` secret: the base64 of `Production.xcconfig`.
- **Results:** it waits for them, writes them to the job summary and fails when a test fails or is blocked. Tests without generated code are left out, because MobileBoost rejects the whole run otherwise; the summary lists them. A test named in `test-ids` is never left out.
- It uses the `MOBILEBOOST_API_KEY` secret and the `MOBILEBOOST_ORG_ID` variable, and the repository's actions allowlist must include `MobileBoostHQ/actions/*@*`. GitHub offers a manual trigger only once the workflow file is on `main`, and runs the schedule only from `main`.
- **The scheduled run** builds nothing. It runs `chc` on the newest build whose metadata says `source: firebase` and `branch: main`, found with `sync.py latest-build`, and warns when that build is more than 7 days old. CircleCI uploads it on every merge into `main` (`.circleci/config.yml`), with `MOBILEBOOST_API_KEY` and `MOBILEBOOST_ORG_ID` from the `napps` context. A failed upload never stops the deployment.
- **Device or simulator:** the build decides. The Firebase build is an `.ipa` and runs on real iPhones only; the builds this workflow makes run on simulators only. On a real iPhone, tests run one at a time, and launch parameters and network conditions don't work.
- **No extensions on simulators:** MobileBoost removes app extensions from a simulator build on upload, so the widget and the share extension can't be tested there.

## Upgrade runs

The upgrade plan compares the upgrade build with main ("compare with main"). On MobileBoost a run has one build, so the specs state what production shows, and the comparison is MobileBoost's visual check: it compares each step's screenshot with the same step of another build's run and groups what changed.

1. Run `tags=upgrade` on `main` (the reference) and on `upgrade/firefox`, both with the same `build`.
2. Start the visual check of the upgrade run with the main build as the reference (web app, or `platform_start_visual_check` with `referenceUploadId`).
3. Every changed group is a regression, or an intended change listed in the plan's target file.

The plan's `automated:` flows stay in CI and its `human:` flows stay manual: neither is a spec here.

## Critical Health Checks

The tests tagged `chc` cover the iOS Critical Health Checks of [ecosia/mobile-acceptance-testing](https://github.com/ecosia/mobile-acceptance-testing). They run weekly on the newest Firebase build of `main`, Tuesdays 22:00 UTC. BrowserStack's scheduled run takes the same kind of build at the same time, so the two setups can be compared over a few weeks:

| Setup | BrowserStack | MobileBoost |
| --- | --- | --- |
| English, normal network | iPhone 13, iOS 15 (`IOS15-M-EN-EN-4G-P.xml`); the omnibox test on iPhone 14, iOS 16 | The scheduled run of `acceptance_test_run.yml`: a real iPhone that MobileBoost assigns, all `chc` tests |
| French region, slow network | iPhone 14, iOS 18, 3.5G (`IOS18-M-FR-EN-35G-P.xml`) | Not covered: MobileBoost has network conditions on simulators only, and the Firebase build doesn't run there |

Each Java class maps to these specs; a spec named twice covers both:

| Java class | Specs |
| --- | --- |
| `HistoryTest` | `library.history` |
| `BookmarksTest` | `library.bookmarks` |
| `BookmarksImportExport` | `library.bookmarks-import-export` |
| `SearchTest` | `search.from-address-bar` |
| `TabsTest` | `tabs.tray`, `tabs.close-and-undo` |
| `NTPTest` | `homepage.layout`, `homepage.shortcuts`, `menu.homepage-options` |
| `OmniboxTest` | `search.ai-tools-signed-in`; `search.ai-chat` repeats it signed out |
| `AccountsLoginTest` (not a CHC) | `accounts.sign-in`, `accounts.web-session`, `accounts.sign-out`, `beta-only` |

The Java suites chain their test methods, so one failed method skips the rest of its class. Compare a class's result with all of its specs' results.

## Caveats

MobileBoost's REST docs don't list `description`, `priority` or `onlyPlatforms` as fields for `POST /tests` or `PATCH /tests`. Their MCP tools accept all three. `sync.py` sends them anyway. If MobileBoost ignores them, `diff` keeps reporting the same change after a push.
