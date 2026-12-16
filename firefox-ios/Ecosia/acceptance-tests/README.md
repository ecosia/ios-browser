# Acceptance tests

The specs of our MobileBoost Platform tests, one file per test. These files are the source of truth: `sync.py` pushes them to MobileBoost, where an agent writes and runs the test code. Change a spec here, in a PR, and not in the MobileBoost dashboard. The next push would overwrite a dashboard edit.

```
acceptance-tests/
  README.md
  sync.py               check, diff, push, pull, env
  sync.test.py          python3 -I firefox-ios/Ecosia/acceptance-tests/sync.test.py
  <area>/<title>.md     one spec per test
  critical-health-checks/  the weekly Critical Health Checks, tag chc
```

## Spec files

```markdown
---
id: A6tcC8YSwVjkUCJS2sZO
title: search.from-address-bar
folder: Upgrade test plan / Search
tags: upgrade-plan, search, smoke
priority: P1
platforms: ios
---
Source: … (the spec MobileBoost writes the test from, in Markdown)
```

- **`id`:** the MobileBoost test id. Leave it empty for a new test: `push` creates it and writes the id back to the file. A file without an id that matches an existing test by title takes that test's id instead of creating a second one.
- **`title`:** the test's name on MobileBoost, and also the file's name. A test in the `Upgrade test plan` folder is named after its flow in `EcosiaUpgrade/test-plan/areas/`, and `check` fails if no flow has that name. The test plan is only on the Firefox upgrade branch; without it, `check` skips this rule.
- **`folder`:** the folder path on MobileBoost. `push` creates any folder that's missing.
- **`tags`:** what runs select on. The smoke set is every test tagged `smoke`.
- **`priority`:** P0 to P3, optional.
- **`platforms`:** restricts the test to these platforms. Leave it empty to run on every platform.
- **Body:** the spec. Changing it makes MobileBoost write the test code again, unless you push with `--no-generate`. Changing the title, tags or folder doesn't.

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

Creates and updates tests to match the files. It never deletes a test: `diff` lists any test that exists only on MobileBoost, so you can bring it into the repo with `pull` or delete it by hand.

```bash
MOBILEBOOST_API_KEY=mb_live_… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py pull
```

Writes every test under `Upgrade test plan` to files, overwriting the local copies. Use it to import tests created in the dashboard, then review the diff before committing.

```bash
MOBILEBOOST_API_KEY=mb_live_… ECOSIA_TEST_PASSWORD=… python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py env ECOSIA_TEST_PASSWORD
```

Copies each named environment variable to the MobileBoost variable of the same name, creating it or replacing its value. A spec names a credential by its variable, for example `ECOSIA_TEST_EMAIL`; the test reads it from MobileBoost. Nothing is copied when one of the names isn't set, and no value is printed.

## CI

[`.github/workflows/acceptance_tests.yml`](../../../.github/workflows/acceptance_tests.yml):

- **Pull requests** that touch this folder or the test plan's areas run `check` and `sync.test.py`.
- **A merge into `main`** that touches this folder first copies the test credentials to MobileBoost with `env`: `ECOSIA_TEST_EMAIL` (repository variable) and `ECOSIA_TEST_PASSWORD` (secret). Then it runs `push` with the `MOBILEBOOST_API_KEY` repository secret. After changing a credential in GitHub, run the workflow by hand on `main` (Actions → Acceptance Tests → Run workflow) to copy it again. Only `main` pushes, so other branches never overwrite its specs on MobileBoost. Tests the push creates get their ids on the runner only, and the job warns with the ids to commit.

[`.github/workflows/acceptance_test_run.yml`](../../../.github/workflows/acceptance_test_run.yml) runs the tests on MobileBoost. Start it by hand (Actions → Acceptance Test Run → Run workflow, or `gh workflow run acceptance_test_run.yml --ref <branch> -f tags=smoke`). It also runs weekly on `main` (see Critical Health Checks below).

- It builds the branch for the iOS Simulator (scheme `Ecosia`, configuration `Testing`, arm64), uploads the zipped `.app` and runs the tests with any of the given `tags` (default `smoke`) or `test-ids`.
- It waits for the results, writes them to the job summary and fails when a test fails or is blocked. Tests without generated code yet are skipped.
- It uses the `MOBILEBOOST_API_KEY` secret and the `MOBILEBOOST_ORG_ID` variable. The build gets its Auth0 client id from the `STAGING_XCCONFIG` secret, so it talks to the staging backend, and its bundle id is `com.ecosia.ecosiaapp.firefox`, not the App Store app's.
- GitHub offers a manual trigger only once the workflow file is on `main`, and runs the schedule only from `main`.
- The upload's metadata carries `trigger` (`schedule` or `workflow_dispatch`), so a MobileBoost schedule can start on the weekly build alone.

## Critical Health Checks

`critical-health-checks/` holds the iOS Critical Health Checks of [ecosia/mobile-acceptance-testing](https://github.com/ecosia/mobile-acceptance-testing), one spec per Java test class, tagged `chc`. They run weekly next to BrowserStack, Tuesdays 22:00 UTC, so the two setups can be compared over a few weeks:

| Setup | BrowserStack | MobileBoost |
| --- | --- | --- |
| English, normal network | iPhone 13, iOS 15 (`IOS15-M-EN-EN-4G-P.xml`); the omnibox test on iPhone 14, iOS 16 | The scheduled run of `acceptance_test_run.yml`: iPhone simulator, MobileBoost's default iOS, all `chc` tests |
| French region, slow network | iPhone 14, iOS 18, 3.5G (`IOS18-M-FR-EN-35G-P.xml`) | A MobileBoost schedule, set up in the web app: tag `chc`, trigger "On build upload" for builds with metadata `trigger: schedule`, locale French (France) with English language, network "Outside the city" |

The Java suites chain their test methods, so one failed method skips the rest of its class. Each spec covers a whole class, so compare a spec's result with its class's result.

## Caveats

MobileBoost's REST docs don't list `description`, `priority` or `onlyPlatforms` as fields for `POST /tests` or `PATCH /tests`. Their MCP tools accept all three. `sync.py` sends them anyway. If MobileBoost ignores them, `diff` keeps reporting the same change after a push.
