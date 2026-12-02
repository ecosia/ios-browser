#!/usr/bin/env python3
"""Merges the subagents' results into the run file in the repository.

Usage: merge.py [--purpose "<text>"] [--summary "<text>"] [--force]

Reads $RUN_DIR (default ~/EcosiaUpgradeRuns/current): run.env, plan.json, sheet.md (from
test_plan.py --todo) and results/*.json (from record.py). Writes
firefox-ios/EcosiaUpgrade/test-plan/runs/<release>/<run dir name>.md, the format of AGENT.md §6:
header with both builds, device, runtime, locale and runner; one row per flow. Rows nobody ran say
"not run"; automated rows say CI runs them. Prints the counts and any selected flow without a result.
"""
import argparse
import json
import os
import re
import shlex
import sys
from pathlib import Path

ROW = re.compile(r"^\| `([^`]+)` \| ([^|]*) \| ([^|]*) \| ([^|]*) \| ([^|]*) \| ([^|]*) \|$")


def load_env(path):
    env = {}
    for line in Path(path).read_text().splitlines():
        if "=" in line and not line.startswith("#"):
            key, value = line.split("=", 1)
            env[key] = shlex.split(value)[0] if value else ""
    return env


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--purpose", default="")
    p.add_argument("--summary", default="")
    p.add_argument("--force", action="store_true", help="overwrite an existing run file")
    a = p.parse_args()

    root = Path(os.environ.get("UPGRADE_TEST_RUN_ROOT", Path.home() / "EcosiaUpgradeRuns"))
    run = Path(os.environ.get("RUN_DIR", root / "current")).resolve()
    env = load_env(run / "run.env")
    plan = json.loads((run / "plan.json").read_text())
    results = {}
    for f in sorted((run / "results").glob("*.json")):
        results.update(json.loads(f.read_text()))
    selected = [fid for ids in plan["areas"].values() for fid in ids]
    missing = [fid for fid in selected if fid not in results]

    sheet = (run / "sheet.md").read_text().splitlines()
    counts_line = next(line for line in sheet if re.match(r"^\d+ flows: ", line))
    rows = []
    for line in sheet:
        m = ROW.match(line)
        if not m:
            continue
        fid, prio, runner = m.group(1), m.group(2).strip(), m.group(3).strip()
        if fid in results:
            r = results[fid]
            result, note, evidence = r["result"], r["note"], ", ".join(r["evidence"])
        elif fid in selected:
            result, note, evidence = "not run", "Selected, but no result was recorded.", ""
        elif runner == "automated":
            result, note, evidence = "not run", "Not run here; CI runs it on the PR.", ""
        else:
            result, note, evidence = "not run", "", ""
        rows.append(f"| `{fid}` | {prio} | {runner} | {result} | {note} | {evidence} |")

    tally = {k: sum(1 for fid in selected if results.get(fid, {}).get("result") == k)
             for k in ("pass", "fail", "blocked", "not run")}
    ran = len(selected) - len(missing)
    summary = f"{ran} agent flow{'' if ran == 1 else 's'} run: " + " · ".join(f"{n} {k}" for k, n in tally.items() if n)
    if missing:
        summary += f"; {len(missing)} selected without a result"
    summary += "." + (f" {a.summary}" if a.summary else "")

    up, mn = env["UPGRADE_SHA"][:10], env["MAIN_SHA"][:10]
    header = [
        f"# Run: {env['RELEASE']}, {env['RUN_DATE']}, {env['RUNNER']}, {env['DEVICE']} {env['RUNTIME_NAME']}, {env['LOCALE']}",
        "",
        f"**Upgrade build:** `{env['UPGRADE_REF']}` at `{up}`, scheme `Ecosia`, Debug, built {env['UPGRADE_BUILT']} · "
        f"**Main build:** `{env['MAIN_REF']}` at `{mn}`, same scheme and configuration, built {env['MAIN_BUILT']}.",
        "",
    ]
    if env.get("UPGRADE_BETA_SHA"):
        header[-1:-1] = [
            "",
            f"**Signed-in flows:** scheme `EcosiaBeta`, BetaDebug (staging), same commits: upgrade at "
            f"`{env['UPGRADE_BETA_SHA'][:10]}` built {env['UPGRADE_BETA_BUILT']}, main at "
            f"`{env['MAIN_BETA_SHA'][:10]}` built {env['MAIN_BETA_BUILT']}. Test account from the runner's password store (AGENT.md §5).",
        ]
    if a.purpose:
        header += [f"**Purpose:** {a.purpose}", ""]
    header += [
        f"**How:** `upgrade-test-run` skill: {env['PAIRS']} simulator pair(s) "
        f"(\"{env['DEVICE']} upgrade-test-run {env['LOCALE']} <n> upgrade|main\"), one subagent per area. "
        f"Evidence: `<flow id>[-<step>]-<build>.png`, kept outside git.",
        "",
        f"**Summary:** {summary}",
        "",
        counts_line,
        "",
        "| Flow | Priority | Runner | Result | Note | Evidence |",
        "| --- | --- | --- | --- | --- | --- |",
    ]

    repo = Path(__file__).resolve().parents[4]
    out = repo / "firefox-ios/EcosiaUpgrade/test-plan/runs" / env["RELEASE"] / f"{run.name}.md"
    if out.exists() and not a.force:
        sys.exit(f"{out.relative_to(repo)} exists; pass --force to overwrite it")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(header + rows) + "\n")
    print(out.relative_to(repo))
    print(summary)
    for fid in missing:
        print(f"no result: {fid}", file=sys.stderr)


if __name__ == "__main__":
    main()
