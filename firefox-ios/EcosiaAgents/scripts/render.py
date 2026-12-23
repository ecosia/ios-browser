#!/usr/bin/env python3
"""Renders agent results as PR comments, PR bodies and Agent Ticket comments.

  render.py review RESULT --sha SHA [--run-url URL]
  render.py qa RESULT --sha SHA [--run-url URL] [--artifact-url URL]
  render.py pr-body RESULT --ticket TICKET_JSON [--jira-url URL]
  render.py fix RESULT --round N
  render.py needs-input RESULT [--on-pr] [--mention LOGIN]  Agent Ticket comment, or PR comment section
  render.py stuck DECISION                                   PR comment

Each PR comment starts with a hidden marker so a later run can find and update it.
"""

import argparse
import json
import sys

MARKERS = {
    "review": "<!-- agent:code-review -->",
    "qa": "<!-- agent:qa -->",
    "fix": "<!-- agent:fix -->",
    "stuck": "<!-- agent:stuck -->",
}


def _finding_lines(findings):
    lines = []
    for f in findings:
        where = f.get("file") or ""
        if where and f.get("line"):
            where = f"{where}:{f['line']}"
        head = f"**{f.get('title', 'Finding')}**"
        if f.get("axis"):
            head += f" · _{f['axis']}_"
        if where:
            head += f" · `{where}`"
        lines.append(f"- {head}")
        detail = f.get("detail") or f.get("evidence")
        if detail:
            lines.append(f"  {detail.strip()}")
    return lines


def review(result, sha, run_url=None):
    blocking, non_blocking = result["blocking"], result["non_blocking"]
    verdict = "✅ Pass" if result["verdict"] == "pass" else "⛔ Block"
    lines = [
        MARKERS["review"],
        f"## Code Reviewer: {verdict}",
        "",
        f"Reviewed `{sha[:10]}` against the Spec and this repo's standards. "
        f"{len(blocking)} blocking, {len(non_blocking)} non-blocking.",
        "",
        result["summary"].strip(),
    ]
    if not result.get("spec_available", True):
        lines += ["", "> ⚠️ No Spec was available, so the Spec axis was skipped."]
    if blocking:
        lines += ["", "### Blocking Findings", "", *_finding_lines(blocking)]
    if non_blocking:
        lines += ["", "<details><summary>Non-blocking Findings, for the human reviewer</summary>", "",
                  *_finding_lines(non_blocking), "", "</details>"]
    if run_url:
        lines += ["", f"<sub>[Run]({run_url})</sub>"]
    return "\n".join(lines) + "\n"


def qa(result, sha, run_url=None, artifact_url=None):
    verdict = {"pass": "✅ Pass", "block": "⛔ Block", "inconclusive": "❔ Inconclusive"}[result["verdict"]]
    lines = [MARKERS["qa"], f"## QA Agent: {verdict}", "", f"Tested `{sha[:10]}` on MobileBoost.", "",
             result["summary"].strip()]
    reports = result.get("report_urls") or []
    if reports:
        lines += ["", "Reports: " + ", ".join(f"[report {i + 1}]({u})" for i, u in enumerate(reports))]
    if result["blocking"]:
        lines += ["", "### Blocking Findings", "", *_finding_lines(result["blocking"])]
        if artifact_url:
            lines += ["", f"Screenshots of the Blocking Findings: [workflow artifact]({artifact_url}) (kept 90 days)."]
    if result.get("non_blocking"):
        lines += ["", "<details><summary>Non-blocking Findings</summary>", "",
                  *_finding_lines(result["non_blocking"]), "", "</details>"]
    if result.get("open_questions"):
        lines += ["", "### Open questions for the author", "", *(f"- {q}" for q in result["open_questions"])]
    if run_url:
        lines += ["", f"<sub>[Run]({run_url})</sub>"]
    return "\n".join(lines) + "\n"


def pr_body(result, ticket, jira_url=None):
    key = ticket["key"]
    jira = f"[{key}]({jira_url.rstrip('/')}/browse/{key})" if jira_url else key
    lines = [
        f"Closes #{ticket['number']}: {ticket['summary']} (Jira: {jira})",
        "",
        "## Summary",
        "",
        result["summary"].strip(),
    ]
    if result.get("testing"):
        lines += ["", "## Testing", "", result["testing"].strip()]
    core = result.get("firefox_core_changes") or []
    lines += ["", "## Firefox core changes", ""]
    lines += [f"- `{c['file']}`: {c['reason']}" for c in core] if core else ["None."]
    lines += [
        "",
        "---",
        "_Opened by the Implementer agent. The Code Reviewer and QA Agent review this draft; "
        "it is handed to a human with the `ready-for-human-review` label once both pass. "
        "See `firefox-ios/EcosiaAgents/README.md`._",
    ]
    return "\n".join(lines) + "\n"


def fix(result, round_number):
    lines = [MARKERS["fix"], f"## Implementer: round {round_number}", "", result["summary"].strip()]
    responses = result.get("responses") or []
    if responses:
        lines += ["", "| Finding | Action | Note |", "| --- | --- | --- |"]
        for r in responses:
            note = (r.get("note") or "").replace("\n", " ").replace("|", "\\|")
            finding = r.get("finding", "").replace("\n", " ").replace("|", "\\|")
            lines.append(f"| {finding} | {r.get('action', '')} | {note} |")
    core = result.get("firefox_core_changes") or []
    if core:
        lines += ["", "Firefox core changes in this round:", *(f"- `{c['file']}`: {c['reason']}" for c in core)]
    return "\n".join(lines) + "\n"


def needs_input(result, on_pr=False, mention=None):
    """Questions for a human, as an Agent Ticket comment or a section of a PR comment."""
    questions = result.get("questions") or []
    if on_pr:
        lines = ["### Questions for a human", "", *(f"1. {q}" for q in questions), "",
                 "Answer in a comment, then remove `agent-stuck` to hand the PR back to the agents."]
        return "\n" + "\n".join(lines) + "\n"
    lines = [f"{'@' + mention + ' ' if mention else ''}The Implementer agent stopped and needs input "
             "before it can continue.", "", result["summary"].strip()]
    if questions:
        lines += ["", *(f"1. {q}" for q in questions)]
    lines += ["", "Answer by editing the description (the Spec), then remove `agent-needs-input` and add "
              "`ready-for-agent` again to restart."]
    return "\n".join(lines) + "\n"


def stuck(decision):
    lines = [MARKERS["stuck"], "## Agents stopped: a human needs to take over", "",
             f"Round {decision['round']}, commit `{decision['sha'][:10]}`. Reasons:", "",
             *(f"- {r}" for r in decision["reasons"]), "",
             "The agents will not act on this PR while it has the `agent-stuck` label. "
             "Remove the label to hand it back to them."]
    return "\n".join(lines) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("kind", choices=["review", "qa", "pr-body", "fix", "needs-input", "stuck"])
    parser.add_argument("input", nargs="?")
    parser.add_argument("--sha")
    parser.add_argument("--run-url")
    parser.add_argument("--artifact-url")
    parser.add_argument("--ticket")
    parser.add_argument("--jira-url")
    parser.add_argument("--round", type=int)
    parser.add_argument("--pr-url")
    parser.add_argument("--on-pr", action="store_true")
    parser.add_argument("--mention")
    args = parser.parse_args(argv)

    data = None
    if args.input:
        with open(args.input) as fh:
            data = json.load(fh)
    if args.kind == "review":
        out = review(data, args.sha, args.run_url)
    elif args.kind == "qa":
        out = qa(data, args.sha, args.run_url, args.artifact_url)
    elif args.kind == "pr-body":
        with open(args.ticket) as fh:
            out = pr_body(data, json.load(fh), args.jira_url)
    elif args.kind == "fix":
        out = fix(data, args.round)
    elif args.kind == "needs-input":
        out = needs_input(data, args.on_pr, args.mention)
    else:
        out = stuck(data)
    sys.stdout.write(out)


if __name__ == "__main__":
    main()
