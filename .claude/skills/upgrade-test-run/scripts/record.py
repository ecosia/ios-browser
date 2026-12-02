#!/usr/bin/env python3
"""Records one flow's result for the run sheet.

Usage: record.py <flow id> <pass|fail|blocked|not run> "<one-line note>" [<evidence file name> ...]

Writes $RUN_DIR/results/<area>.json (RUN_DIR defaults to ~/EcosiaUpgradeRuns/current). Evidence names
are the ones evidence.sh printed; they must exist in $RUN_DIR/evidence. Record again to replace a
result. Judge with AGENT.md §4: a difference listed under the target's intended changes is a pass
that names the change; wrong on both builds is a fail with "also on main".
"""
import json
import os
import sys
from pathlib import Path

RESULTS = ("pass", "fail", "blocked", "not run")


def main():
    if len(sys.argv) < 4 or sys.argv[2] not in RESULTS:
        sys.exit(__doc__)
    fid, result, note, evidence = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
    root = Path(os.environ.get("UPGRADE_TEST_RUN_ROOT", Path.home() / "EcosiaUpgradeRuns"))
    run = Path(os.environ.get("RUN_DIR", root / "current")).resolve()
    plan = json.loads((run / "plan.json").read_text())
    area = next((a for a, ids in plan["areas"].items() if fid in ids), None)
    if area is None:
        sys.exit(f"{fid} isn't in this run's plan ({run / 'plan.json'})")
    note = " ".join(note.split()).replace("|", "/")
    if result in ("fail", "blocked") and not note:
        sys.exit(f"a {result} needs a note saying what and why")
    missing = [e for e in evidence if not (run / "evidence" / e).exists()]
    if missing:
        sys.exit(f"not in {run / 'evidence'}: {', '.join(missing)}")
    path = run / "results" / f"{area}.json"
    path.parent.mkdir(exist_ok=True)
    data = json.loads(path.read_text()) if path.exists() else {}
    data[fid] = {"result": result, "note": note, "evidence": evidence}
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    print(f"{fid}: {result}")


if __name__ == "__main__":
    main()
