#!/usr/bin/env python3
"""Picks the agent flows of a run and writes one subagent brief per area.

Usage: select_flows.py <release> [<area> | <flow id> ...] [--from-run <run file>] --out <run dir>
                       [--pairs N] [--print-areas]

  no selector      every agent flow of the area files and targets/<release>.md
  <area>           every agent flow of areas/<area>.md ("target" for the target file)
  <flow id>        that flow
  --from-run F     the flows run file F gave a result (pass, fail, blocked): re-runs a run

Writes <run dir>/plan.json and <run dir>/briefs/<area>.md (the flows' text, verbatim, plus the target's
intended changes), and prints "<area> TAB <number of flows> TAB ecosia|beta" per area. Automated and
human flows are skipped with a note on stderr: a run never does them.

Flows signed in to a test account (Setup: `signed in as "<account>" (beta build)`) need the EcosiaBeta
build (staging: the test accounts exist there only, AGENT.md §1, §5). Whatever their area, they go to one
brief, "signed-in", marked beta: they share the account's state. The brief keeps the plan's order, except
that flows whose steps sign out go last, so every other flow still finds the account signed in (with
`accounts update-paths.account-and-impact`, accounts.sign-out runs after account-and-impact).
prepare.sh builds the beta apps only when that brief exists, and checks the accounts in plan.json.
"""
import argparse
import json
import os
import re
import sys
from pathlib import Path

SKILL = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True


def repo_root():
    here = SKILL
    while not (here / ".git").exists():
        here = here.parent
    return here


REPO = repo_root()
sys.path.insert(0, str(REPO / "firefox-ios/EcosiaUpgrade/tools"))
import test_plan  # noqa: E402

PLAN = REPO / test_plan.PLAN_DIR
BETA_AREA = "signed-in"
SIGNED_IN = re.compile(r'signed in as "([^"]+)"')
SIGNS_OUT = re.compile(r"^\d+\..*\bsign(s|ing)? out\b", re.I | re.M)  # a numbered step that signs out
RESULT_ROW = re.compile(r"^\| `([^`]+)` \| [^|]* \| ([^|]*) \| ([^|]*) \|")


def flow_text(path, flow):
    """The flow's Markdown, from its heading to the next level-2 heading or diagram."""
    lines = Path(path).read_text().splitlines()
    out = []
    for line in lines[flow.line - 1:]:
        if out and (line.startswith("## ") or line.startswith("```mermaid")):
            break
        out.append(line)
    return "\n".join(out).strip()


def section(path, title):
    text = Path(path).read_text()
    m = re.search(rf"^## {re.escape(title)}\n(.*?)(?=^## |^```mermaid|\Z)", text, re.S | re.M)
    return m.group(1).strip() if m else ""


def variant(template, beta):
    """Keeps the template's <!-- beta --> blocks for the signed-in brief, its <!-- ecosia --> blocks
    for the others, and drops the markers."""
    keep, drop = ("beta", "ecosia") if beta else ("ecosia", "beta")
    template = re.sub(rf"<!-- {drop} -->.*?<!-- /{drop} -->\n?", "", template, flags=re.S)
    return re.sub(rf"<!-- /?{keep} -->\n?", "", template)


def from_run(path):
    ids = []
    for line in Path(path).read_text().splitlines():
        m = RESULT_ROW.match(line)
        if m and m.group(3).strip() in ("pass", "fail", "blocked"):
            ids.append(m.group(1))
    if not ids:
        sys.exit(f"{path}: no flow has a result")
    return ids


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("release")
    p.add_argument("selectors", nargs="*")
    p.add_argument("--from-run")
    p.add_argument("--out", required=True)
    a = p.parse_args()

    target = PLAN / "targets" / f"{a.release}.md"
    if not target.exists():
        sys.exit(f"no target file {target.relative_to(REPO)}")
    files = [pf for pf in test_plan.plan_files(str(PLAN)) if not test_plan.in_targets(pf.path)]
    files.append(test_plan.parse_file(str(target)))
    by_area = {}
    for pf in files:
        area = "target" if test_plan.in_targets(pf.path) else Path(pf.path).stem
        by_area[area] = pf
    flows = {f.id: (area, pf, f) for area, pf in by_area.items() for f in pf.flows}

    wanted = list(a.selectors) + (from_run(a.from_run) if a.from_run else [])
    chosen = []
    if not wanted:
        chosen = list(flows)
    for s in wanted:
        if s in by_area:
            chosen += [f.id for f in by_area[s].flows]
        elif s in flows:
            chosen.append(s)
        else:
            sys.exit(f"'{s}' is neither an area ({', '.join(sorted(by_area))}) nor a flow id")

    plan, seen = {}, set()
    for fid in chosen:
        if fid in seen:
            continue
        seen.add(fid)
        area, pf, f = flows[fid]
        if f.runner != "agent":
            print(f"skipped {fid}: {f.runner}" + (f" ({f.human})" if f.human else f" ({f.automated})"), file=sys.stderr)
            continue
        account = SIGNED_IN.search(f.setup or "")
        if account:
            area = BETA_AREA
        plan.setdefault(area, []).append({
            "id": fid, "priority": f.priority, "setup": f.setup,
            "file": os.path.relpath(pf.path, REPO), "text": flow_text(pf.path, f),
            "account": account.group(1) if account else None,
        })
    if not plan:
        sys.exit("no agent flow selected")
    if BETA_AREA in plan:  # stable: the plan's order, sign-out flows last
        plan[BETA_AREA].sort(key=lambda f: bool(SIGNS_OUT.search(f["text"])))

    out = Path(a.out)
    (out / "briefs").mkdir(parents=True, exist_ok=True)
    intended = section(target, "Intended changes")
    template = (SKILL / "subagent.md").read_text()
    for area, area_flows in plan.items():
        beta = area == BETA_AREA
        body = "\n\n".join(re.sub(r"^## ", "### ", f["text"]) for f in area_flows)
        accounts = sorted({f["account"] for f in area_flows if f["account"]})
        brief = (variant(template, beta)
                 .replace("{{AREA}}", area)
                 .replace("{{UPGRADE}}", "upgrade-beta" if beta else "upgrade")
                 .replace("{{MAIN}}", "main-beta" if beta else "main")
                 .replace("{{ACCOUNTS}}", ", ".join(f'"{x}"' for x in accounts))
                 .replace("{{RELEASE}}", a.release)
                 .replace("{{FLOW_IDS}}", ", ".join(f"`{f['id']}`" for f in area_flows))
                 .replace("{{FLOWS}}", body)
                 .replace("{{INTENDED}}", intended)
                 .replace("{{REPO}}", str(REPO))
                 .replace("{{SCRIPTS}}", str(SKILL / "scripts")))
        (out / "briefs" / f"{area}.md").write_text(brief)
    (out / "plan.json").write_text(json.dumps(
        {"release": a.release, "areas": {k: [f["id"] for f in v] for k, v in plan.items()},
         "beta_areas": [k for k in plan if k == BETA_AREA],
         "accounts": sorted({f["account"] for v in plan.values() for f in v if f["account"]})},
        indent=2) + "\n")
    for area, area_flows in plan.items():
        print(f"{area}\t{len(area_flows)}\t{'beta' if area == BETA_AREA else 'ecosia'}")


if __name__ == "__main__":
    main()
