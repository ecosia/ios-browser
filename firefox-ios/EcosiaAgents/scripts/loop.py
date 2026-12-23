#!/usr/bin/env python3
"""Decides the next step for an agent pull request from the state GitHub already holds.

  loop.py decide --pr N      print {"action": ..., ...} as JSON
  loop.py round --pr N       print the highest Agent-Round trailer on the PR's commits

Actions:
  wait      something is still running, or a step was already requested for this commit
  fix       a Blocking Finding or failing CI job: dispatch the Implementer
  qa        code review and CI are green and QA has not run on this commit
  handback  every Verdict and CI job is green: hand the PR to the Human Gate
  stuck     the round limit is reached, or an agent reported an error
  none      not an open agent PR, or a human has taken over

The commit statuses agent/code-review, agent/qa and agent/fix double as idempotency keys: each
is set before the step it names is dispatched, so a second evaluation of the same commit waits.
Needs GH_TOKEN and GITHUB_REPOSITORY for the CLI.
"""

import argparse
import json
import os
import re
import subprocess
import sys

AGENT_BRANCH_PREFIX = "agent/"
ROUND_TRAILER = re.compile(r"^Agent-Round:\s*(\d+)\s*$", re.MULTILINE)
# Check runs of the agents themselves are not CI: their outcome arrives as a commit status.
AGENT_CHECK_PREFIXES = ("Agent ·", "QA ·")
FAILED_CONCLUSIONS = {"failure", "timed_out", "startup_failure"}
# Cancelled runs were superseded by a newer push; neutral and skipped runs never block.
IGNORED_CONCLUSIONS = {"cancelled", "skipped", "neutral", "stale"}

LABEL_READY = "ready-for-human-review"
LABEL_STUCK = "agent-stuck"
LABEL_SNAPSHOTS = "needs-snapshot-record"


def highest_round(commit_messages):
    rounds = [int(m) for msg in commit_messages for m in ROUND_TRAILER.findall(msg)]
    return max(rounds, default=0)


def ci_state(check_runs):
    """'pending', 'failure' or 'success' over the non-agent check runs of one commit."""
    relevant = [c for c in check_runs if not c["name"].startswith(AGENT_CHECK_PREFIXES)]
    failed = [c["name"] for c in relevant if c.get("conclusion") in FAILED_CONCLUSIONS]
    pending = [c["name"] for c in relevant if c["status"] != "completed" or c.get("conclusion") == "action_required"]
    if pending:
        return "pending", pending
    if failed:
        return "failure", failed
    return "success", []


def decide(pr, statuses, check_runs, commit_messages, max_rounds):
    """Pure decision over a snapshot of one PR. `statuses` maps context -> state."""
    sha = pr["head"]["sha"]
    result = {"pr": pr["number"], "sha": sha, "round": highest_round(commit_messages), "reasons": []}

    def outcome(action, *reasons):
        result["action"] = action
        result["reasons"].extend(reasons)
        return result

    labels = {label["name"] for label in pr.get("labels", [])}
    if pr["state"] != "open" or not pr["head"]["ref"].startswith(AGENT_BRANCH_PREFIX):
        return outcome("none", "not an open agent pull request")
    if LABEL_STUCK in labels:
        return outcome("none", f"{LABEL_STUCK}: a human has taken over")
    if LABEL_SNAPSHOTS in labels:
        return outcome("wait", "snapshot references are being re-recorded")

    review = statuses.get("agent/code-review")
    qa = statuses.get("agent/qa")
    fix = statuses.get("agent/fix")
    errored = [name for name, state in (("code review", review), ("QA", qa), ("Implementer", fix))
               if state == "error"]
    if errored:
        return outcome("stuck", f"the {' and '.join(errored)} agent could not reach a Verdict")

    ci, ci_names = ci_state(check_runs)
    review_running = review in (None, "pending")
    if ci == "pending" or review_running:
        running = [f"CI running: {n}" for n in ci_names] if ci == "pending" else []
        return outcome("wait", *running, *(["code review running"] if review_running else []))

    failing = []
    if ci == "failure":
        failing += [f"CI failed: {n}" for n in ci_names]
    if review == "failure":
        failing.append("code review found Blocking Findings")
    if qa == "failure":
        failing.append("QA found Blocking Findings")
    if failing:
        if fix is not None:
            return outcome("wait", "a fix was already requested for this commit", *failing)
        if result["round"] >= max_rounds:
            return outcome("stuck", f"round limit of {max_rounds} reached", *failing)
        return outcome("fix", *failing)

    if qa is None:
        return outcome("qa", "code review and CI are green")
    if qa == "pending":
        return outcome("wait", "QA running")
    if LABEL_READY in labels and not pr.get("draft", False):
        return outcome("none", "already handed to the Human Gate")
    return outcome("handback", "code review, QA and CI are green")


def _gh(*args):
    out = subprocess.run(["gh", "api", *args], check=True, capture_output=True, text=True).stdout
    return json.loads(out) if out.strip() else None


def _gh_paginated(path, key=None):
    out = subprocess.run(["gh", "api", "--paginate", path], check=True, capture_output=True, text=True).stdout
    # --paginate concatenates JSON documents; decode them one after another.
    decoder, items, index = json.JSONDecoder(), [], 0
    while index < len(out):
        while index < len(out) and out[index].isspace():
            index += 1
        if index >= len(out):
            break
        doc, index = decoder.raw_decode(out, index)
        items.extend(doc[key] if key else doc)
    return items


def collect(number):
    repo = os.environ["GITHUB_REPOSITORY"]
    pr = _gh(f"repos/{repo}/pulls/{number}")
    sha = pr["head"]["sha"]
    combined = _gh(f"repos/{repo}/commits/{sha}/status?per_page=100")
    # The combined status lists the latest state per context.
    statuses = {s["context"]: s["state"] for s in combined.get("statuses", [])}
    check_runs = _gh_paginated(f"repos/{repo}/commits/{sha}/check-runs?per_page=100", key="check_runs")
    commits = _gh_paginated(f"repos/{repo}/pulls/{number}/commits?per_page=100")
    messages = [c["commit"]["message"] for c in commits]
    return pr, statuses, check_runs, messages


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("decide")
    p.add_argument("--pr", required=True, type=int)
    p.add_argument("--max-rounds", type=int, default=int(os.environ.get("AGENTS_MAX_FIX_ROUNDS") or 3))
    p = sub.add_parser("round")
    p.add_argument("--pr", required=True, type=int)
    args = parser.parse_args(argv)

    pr, statuses, check_runs, messages = collect(args.pr)
    if args.command == "round":
        print(highest_round(messages))
        return
    print(json.dumps(decide(pr, statuses, check_runs, messages, args.max_rounds)))


if __name__ == "__main__":
    sys.exit(main())
