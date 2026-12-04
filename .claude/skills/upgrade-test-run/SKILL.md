---
name: upgrade-test-run
description: Run the Firefox upgrade test plan's agent flows (firefox-ios/EcosiaUpgrade/test-plan) on iOS Simulator pairs, upgrade build against main, one subagent per area, and write the run file. Use for "run the upgrade test plan", "parity check", "re-run the failed flows of <run>". Arguments, release first, e.g. `160.1 settings menu`, `160.1 --from-run runs/160.1/2026-11-30-agent-iphone13mini-de.md`.
---

# Upgrade test run

Turns [`test-plan/AGENT.md`](../../../firefox-ios/EcosiaUpgrade/test-plan/AGENT.md) into one command. AGENT.md stays the reference for how flows are judged (§4) and recorded (§6); this skill does the setup, hands the flows out, and merges the results.

Arguments: `<release> [<area> | <flow id> ...] [--from-run <run file>] [--pairs N] [--locale de] [--device "iPhone 13 mini"] [--upgrade-ref <ref>] [--main-ref <ref>]`. No selector runs every agent flow (89 on 160.1, in 21 areas). `--from-run` re-runs the flows a run file has results for.

**Flows signed in to a test account** (Setup `signed in as "<account>" (beta build)`; five on 160.1: `accounts.sign-in`, `.invisible-tab`, `.web-session`, `.sign-out`, `update-paths.account-and-impact`) need scheme `EcosiaBeta` (bundle `com.ecosia.ecosiaapp.firefox`, staging: the accounts exist there only). Whatever their area, they go to one brief, `signed-in`, in the plan's order with the flows that sign out last, and only then does prepare also build both branches' beta apps. Their credentials follow AGENT.md §5: `account.sh` copies the username and password from the user's password store to the simulator's pasteboard and the subagent pastes them; neither ever reaches a transcript, brief, run file or the diary. Stores, set up by the user once per Mac (the script's header has the commands): the macOS Keychain (default, item "ecosia-upgrade-test-run: <account>"), or Bitwarden (`bw`, with `<account> TAB bitwarden:<item id>` in `~/EcosiaUpgradeRuns/accounts.tsv`, outside git). Without them, or when the copy doesn't reach the simulator, the signed-in flows are recorded as blocked with the reason `account.sh` prints; prepare checks each selected account at its end and warns.

**Known blocker (2026-12-02, Xcode 27.2, iOS 26.5):** `simctl pbcopy` doesn't reach the simulator's pasteboard; every booted simulator mirrors the Mac's clipboard instead (with Simulator's PasteboardAutomaticSync off too, and after a reboot). So `account.sh` blocks even with the account set up, and `simctl pbpaste` shows the user's own clipboard: never run it from a subagent.

Scripts are in `.claude/skills/upgrade-test-run/scripts/` (below: `$S`). Builds, simulators' apps and evidence live in `~/EcosiaUpgradeRuns` (`UPGRADE_TEST_RUN_ROOT` to change), outside git.

## 1. Prepare (one script, in the background)

```bash
S=.claude/skills/upgrade-test-run/scripts
$S/prepare.sh <release> [selectors] [options] --runner "agent: <your model name>"
```

Run it with `run_in_background`: a build from scratch takes 20 to 40 minutes, an app whose code didn't change is reused. It:

1. picks the flows (`select_flows.py`) and writes one brief per area to `<run dir>/briefs/<area>.md`: the flows' text, the target's intended changes, and how to drive the simulators;
2. creates or reuses the simulator pairs (`sims.sh`): "iPhone 13 mini upgrade-test-run de <n> upgrade|main", German, keyboard tip and auto-correction off; as many pairs as areas, at most 3;
3. builds `origin/upgrade/firefox` and `origin/main` (`build.sh`): scheme `Ecosia`, Debug, and with the `signed-in` brief also scheme `EcosiaBeta`, BetaDebug (labels `upgrade-beta`, `main-beta`: their own apps, the same worktree); one detached worktree and one DerivedData per branch under `~/EcosiaUpgradeRuns/builds`, the user scripts built with webpack (an app without them is rejected), `Client.app` copied out, then the intermediates deleted (the disk filled on 2026-11-30);
4. installs each production build on its simulators (the `signed-in` subagent swaps in the beta apps and puts these back), writes the run sheet (`test_plan.py --todo`) and `run.env`, and points `~/EcosiaUpgradeRuns/current` at the run.

Its last lines give `RUN_DIR`, both commits (and the beta builds'), the pairs and the areas, each with its scheme (`ecosia` or `beta`). If a build fails, stop and report the log's errors (`~/EcosiaUpgradeRuns/builds/logs/`).

**While it runs,** if the user is there: the simulator tool asks once per simulator it hasn't driven. Take one `screenshot` of each simulator of the pairs (`device: <udid>`) as soon as `sims.sh` has printed them (or right after prepare), so the questions come now and not from a subagent later.

## 2. Hand out the areas

One subagent per area, each with its own pair; never two subagents on one pair. With more areas than pairs, start one per pair and give a pair its next area when its subagent reports. Spawn them in one message, in the background, with this prompt:

> Read `<RUN_DIR>/briefs/<area>.md` and do what it says. Upgrade simulator: `<udid>`. Main simulator: `<udid>`. RUN_DIR=`<RUN_DIR>`.

A subagent records each flow with `record.py` into `<RUN_DIR>/results/<area>.json` and replies with one line per flow. Don't re-run its flows yourself; if it blocks on something, answer it with `SendMessage` or record the flows as blocked.

## 3. Merge and check

```bash
RUN_DIR=<run dir> $S/merge.py --purpose "<why this run>" --summary "<the findings in a sentence or two>"
```

It writes `firefox-ios/EcosiaUpgrade/test-plan/runs/<release>/<date>-agent-<device>-<locale>.md` with both builds, the device, runtime, locale, runner and every row. Before you trust it:

- Read every fail and blocked note, and open their evidence (`<RUN_DIR>/evidence/`). Check each fail against AGENT.md §4: is the difference in the target's intended changes? Is it on main too ("also on main")? A subagent's result is a claim; fix the row with `record.py` and merge again (`--force`) if it's wrong.
- For a re-run (`--from-run`), compare each result with the earlier run's and say in the summary which changed.
- Then AGENT.md §6 step 5: every fail is a regression (child of MOB-5047) or an accepted change, and the run gets a diary entry. Filing tickets is the session's that owns Jira; list the fails with their evidence paths for it.

## Helpers

Each script's header says more. The subagent brief explains how to use them; the short version:

| Script | Does |
| --- | --- |
| `screen.sh <udid> [--find\|--wait <text>]` | the screen as text (Vision OCR) with tap points in device points; no image |
| `peek.sh <udid>` | screenshot scaled to points (pixel = point), for a look |
| `evidence.sh <udid> <flow> upgrade\|main [<step>]` | saves `<flow>[-<step>]-<build>.png` to the run's evidence, prints a viewable copy |
| `open-url.sh <udid> <url>` | opens a URL in a new tab through `ecosia://open-url?url=`; reports the "In „Ecosia“ öffnen?" prompt's button |
| `accept-open-prompt.sh <udid>` | `tap <x> <y>` for that prompt's "Öffnen", or `no prompt` |
| `keys.py "<text>"` | key taps for the German keyboard; the tool's `text` action swaps y/z and garbles symbols |
| `fresh-install.sh <udid> upgrade\|main\|upgrade-beta\|main-beta` | uninstall (both schemes' apps), install, launch |
| `update-from-main.sh <udid> main`, then `... upgrade` (or `main-beta`, `upgrade-beta`) | main fresh, state, upgrade over it (data kept) |
| `account.sh <udid> "<account>" username\|password`, `account.sh <udid> clear`, `account.sh --check ["<account>"]` | a test account's field from the Keychain or Bitwarden to the simulator's pasteboard, never printed, checked to have arrived; else `blocked: <reason>` |
| `record.py <flow> <result> "<note>" [evidence...]` | one row of the results |

A shell can't tap: taps, swipes and long-presses go through the simulator tool (`mcp__Claude_Code_iOS_Simulator__control`). The helpers remove the screenshots needed to find what to tap, and the typing that goes wrong.

## Cleaning up

The simulators stay for the next run (the tool remembers them; new ones need the user's OK again). The newest two apps per branch stay in `~/EcosiaUpgradeRuns/builds/apps`; each branch's worktree and DerivedData (packages, module caches) stay to make the next build faster. To free everything: `git worktree remove --force ~/EcosiaUpgradeRuns/builds/checkouts/<branch>` for both branches, then delete `~/EcosiaUpgradeRuns/builds`. Evidence folders are for the tickets; delete them once attached.
