#!/usr/bin/env python3
"""Reads Agent Tickets: GitHub issues that mirror a MOB Jira ticket for the agents.

  issue.py check ISSUE                 exit 1 and list the problems unless ISSUE is an Agent Ticket
  issue.py ticket ISSUE --out SPEC     write the Spec as Markdown, print the ticket as JSON
  issue.py for-pr PR --out SPEC        the same for the Agent Ticket a pull request closes

An Agent Ticket is an open issue written by a repository member, titled "[MOB-1234] Summary",
labelled ready-for-agent. Its body is the Spec. Uses the gh CLI, with GH_TOKEN and GITHUB_REPOSITORY.
"""

import argparse
import json
import os
import re
import subprocess
import sys

LABEL_READY = "ready-for-agent"
TRUSTED_AUTHORS = {"OWNER", "MEMBER", "COLLABORATOR"}
KEY_IN_TITLE = re.compile(r"^\s*\[(MOB-\d+)\]\s*(.*)$", re.IGNORECASE)


def _gh(*args):
    out = subprocess.run(["gh", *args], check=True, capture_output=True, text=True).stdout
    return json.loads(out) if out.strip() else None


def get_issue(number):
    return _gh("api", f"repos/{os.environ['GITHUB_REPOSITORY']}/issues/{number}")


def parse_title(title):
    """("MOB-1234", "Summary") from "[MOB-1234] Summary", or (None, title)."""
    match = KEY_IN_TITLE.match(title or "")
    if not match:
        return None, (title or "").strip()
    return match.group(1).upper(), match.group(2).strip()


def eligibility_problems(issue):
    problems = []
    if "pull_request" in issue:
        problems.append("it is a pull request, not an issue")
    if issue.get("state") != "open":
        problems.append("the issue is closed")
    if LABEL_READY not in {label["name"] for label in issue.get("labels", [])}:
        problems.append(f"it is not labelled {LABEL_READY}")
    if issue.get("author_association") not in TRUSTED_AUTHORS:
        problems.append("it was not written by a member of the repository")
    if parse_title(issue.get("title"))[0] is None:
        problems.append('its title does not start with the Jira key, like "[MOB-1234] Summary"')
    if not (issue.get("body") or "").strip():
        problems.append("its description, the Spec, is empty")
    return problems


def spec_markdown(issue):
    key, summary = parse_title(issue["title"])
    return "\n".join([
        f"# {key}: {summary}",
        "",
        f"Agent Ticket: {issue['html_url']}",
        "",
        (issue.get("body") or "").strip(),
        "",
    ])


def ticket_json(issue):
    key, summary = parse_title(issue["title"])
    return {
        "number": issue["number"],
        "key": key,
        "summary": summary,
        "url": issue["html_url"],
        "labels": [label["name"] for label in issue.get("labels", [])],
        # Who the agents ping when they stop: the first assignee, else the author.
        "owner": ((issue.get("assignees") or [None])[0] or issue.get("user") or {}).get("login"),
    }


def issue_for_pr(pr):
    refs = _gh("pr", "view", str(pr), "--repo", os.environ["GITHUB_REPOSITORY"],
               "--json", "closingIssuesReferences")["closingIssuesReferences"]
    if not refs:
        return None
    return get_issue(refs[0]["number"])


def _write(issue, out):
    with open(out, "w", encoding="utf-8") as fh:
        fh.write(spec_markdown(issue))
    print(json.dumps(ticket_json(issue)))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("check")
    p.add_argument("issue", type=int)
    p = sub.add_parser("ticket")
    p.add_argument("issue", type=int)
    p.add_argument("--out", required=True)
    p = sub.add_parser("for-pr")
    p.add_argument("pr", type=int)
    p.add_argument("--out", required=True)
    args = parser.parse_args(argv)

    if args.command == "check":
        problems = eligibility_problems(get_issue(args.issue))
        for problem in problems:
            print(problem)
        return 1 if problems else 0
    if args.command == "ticket":
        _write(get_issue(args.issue), args.out)
        return 0
    issue = issue_for_pr(args.pr)
    if issue is None:
        print(f"PR #{args.pr} closes no issue", file=sys.stderr)
        return 1
    _write(issue, args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
