#!/usr/bin/env python3
"""Unit tests for the agent scripts. Run: python3 firefox-ios/EcosiaAgents/scripts/test_scripts.py"""

import json
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import claude_result  # noqa: E402
import guardrails  # noqa: E402
import issue  # noqa: E402
import loop  # noqa: E402
import render  # noqa: E402


def pr(labels=(), draft=True, ref="agent/mob-1-x", state="open"):
    return {"number": 7, "state": state, "draft": draft, "head": {"sha": "a" * 40, "ref": ref},
            "labels": [{"name": n} for n in labels]}


def check(name, conclusion="success", status="completed"):
    return {"name": name, "status": status, "conclusion": conclusion}


GREEN_CI = [check("Execute Merge Tests"), check("build"), check("Agent · code review", "failure")]
ROUND_1 = ["[MOB-1] Add thing\n\nAgent-Round: 0", "[MOB-1] Fix review\n\nAgent-Round: 1"]


class DecideTests(unittest.TestCase):
    def decide(self, statuses, checks=GREEN_CI, labels=(), messages=ROUND_1, **kw):
        return loop.decide(pr(labels, **kw), statuses, checks, messages, max_rounds=3)["action"]

    def test_waits_while_ci_runs(self):
        self.assertEqual(self.decide({"agent/code-review": "success"}, [check("build", None, "in_progress")]), "wait")

    def test_waits_for_code_review(self):
        self.assertEqual(self.decide({}), "wait")
        self.assertEqual(self.decide({"agent/code-review": "pending"}), "wait")

    def test_agent_check_runs_are_not_ci(self):
        self.assertEqual(self.decide({"agent/code-review": "success"}), "qa")

    def test_review_block_requests_fix(self):
        self.assertEqual(self.decide({"agent/code-review": "failure"}), "fix")

    def test_ci_failure_requests_fix(self):
        self.assertEqual(self.decide({"agent/code-review": "success"}, [check("build", "failure")]), "fix")

    def test_cancelled_ci_does_not_block(self):
        self.assertEqual(self.decide({"agent/code-review": "success"}, [check("build", "cancelled")]), "qa")

    def test_fix_is_requested_once_per_commit(self):
        self.assertEqual(self.decide({"agent/code-review": "failure", "agent/fix": "pending"}), "wait")

    def test_round_limit_makes_it_stuck(self):
        messages = ROUND_1 + ["x\n\nAgent-Round: 2", "y\n\nAgent-Round: 3"]
        self.assertEqual(self.decide({"agent/code-review": "failure"}, messages=messages), "stuck")

    def test_agent_error_makes_it_stuck(self):
        self.assertEqual(self.decide({"agent/code-review": "success", "agent/qa": "error"}), "stuck")

    def test_failed_fix_run_makes_it_stuck(self):
        self.assertEqual(self.decide({"agent/code-review": "failure", "agent/fix": "error"}), "stuck")

    def test_qa_runs_after_green_review(self):
        self.assertEqual(self.decide({"agent/code-review": "success", "agent/qa": "pending"}), "wait")
        self.assertEqual(self.decide({"agent/code-review": "success", "agent/qa": "failure"}), "fix")

    def test_handback_when_all_green(self):
        self.assertEqual(self.decide({"agent/code-review": "success", "agent/qa": "success"}), "handback")

    def test_handback_once(self):
        statuses = {"agent/code-review": "success", "agent/qa": "success"}
        self.assertEqual(self.decide(statuses, labels=["ready-for-human-review"], draft=False), "none")

    def test_stuck_label_means_hands_off(self):
        self.assertEqual(self.decide({"agent/code-review": "failure"}, labels=["agent-stuck"]), "none")

    def test_snapshot_recording_waits(self):
        self.assertEqual(self.decide({"agent/code-review": "failure"}, labels=["needs-snapshot-record"]), "wait")

    def test_ignores_human_branches(self):
        self.assertEqual(self.decide({"agent/code-review": "failure"}, ref="je-mob-1-x"), "none")

    def test_highest_round(self):
        self.assertEqual(loop.highest_round(["no trailer", "a\n\nAgent-Round: 2\n", "b\n\nAgent-Round: 1"]), 2)
        self.assertEqual(loop.highest_round([]), 0)


class GuardrailTests(unittest.TestCase):
    def test_forbidden_paths(self):
        paths = [".github/workflows/x.yml", "firefox-ios/Client/Configuration/Common.xcconfig",
                 "BrowserKit/Sources/A.swift", "firefox-ios/EcosiaAgents/scripts/loop.py",
                 "firefox-ios/Client.xcodeproj/project.pbxproj", "Package.resolved"]
        self.assertEqual([p for p, _ in guardrails.violations(paths)], paths)

    def test_allowed_paths(self):
        paths = ["firefox-ios/Ecosia/UI/NTP/Foo.swift", "firefox-ios/Client/Frontend/Browser/Bar.swift",
                 "firefox-ios/EcosiaTests/FooTests.swift"]
        self.assertEqual(guardrails.violations(paths), [])


class ClaudeResultTests(unittest.TestCase):
    def transcript(self, text, subtype="success"):
        return [json.dumps({"type": "assistant"}), json.dumps({"type": "result", "subtype": subtype, "result": text})]

    def test_parses_last_fenced_block(self):
        text = 'Done.\n```json\n{"status": "x"}\n```\nthen\n```json\n{"status": "implemented", "summary": "ok"}\n```'
        data = claude_result.parse(claude_result.final_message(self.transcript(text)), "implement")
        self.assertEqual(data["status"], "implemented")

    def test_rejects_unfinished_run(self):
        with self.assertRaises(ValueError):
            claude_result.final_message(self.transcript("", subtype="error_max_turns"))

    def test_rejects_inconsistent_verdict(self):
        with self.assertRaises(ValueError):
            claude_result.parse('{"verdict": "block", "summary": "", "blocking": [], "non_blocking": []}', "review")
        with self.assertRaises(ValueError):
            claude_result.parse('{"verdict": "pass", "summary": "", "blocking": [{}], "non_blocking": []}', "review")


class IssueTests(unittest.TestCase):
    def issue(self, title="[MOB-12] Add a toggle", labels=("ready-for-agent",), author="MEMBER",
              body="AC 1", state="open"):
        return {"number": 7, "title": title, "labels": [{"name": n} for n in labels], "state": state,
                "author_association": author, "body": body, "html_url": "https://github.com/o/r/issues/7"}

    def test_agent_ticket(self):
        self.assertEqual(issue.eligibility_problems(self.issue()), [])

    def test_issue_by_an_outsider_is_rejected(self):
        problems = issue.eligibility_problems(self.issue(author="NONE"))
        self.assertTrue(any("member" in p for p in problems))

    def test_title_needs_the_jira_key(self):
        problems = issue.eligibility_problems(self.issue(title="Add a toggle"))
        self.assertTrue(any("Jira key" in p for p in problems))

    def test_empty_spec_is_rejected(self):
        self.assertTrue(issue.eligibility_problems(self.issue(body="  ")))

    def test_parse_title(self):
        self.assertEqual(issue.parse_title("[mob-12]  Add a toggle"), ("MOB-12", "Add a toggle"))
        self.assertEqual(issue.parse_title("Add [MOB-12]"), (None, "Add [MOB-12]"))

    def test_spec_markdown(self):
        spec = issue.spec_markdown(self.issue())
        self.assertTrue(spec.startswith("# MOB-12: Add a toggle"))
        self.assertIn("AC 1", spec)


class RenderTests(unittest.TestCase):
    def test_review_comment_has_marker_and_findings(self):
        result = {"verdict": "block", "summary": "One gap.", "spec_available": True,
                  "blocking": [{"axis": "spec", "title": "Missing toggle", "file": "A.swift", "line": 3, "detail": "AC 2"}],
                  "non_blocking": []}
        body = render.review(result, "b" * 40)
        self.assertTrue(body.startswith(render.MARKERS["review"]))
        self.assertIn("`A.swift:3`", body)
        self.assertIn("1 blocking, 0 non-blocking", body)

    def test_pr_body_closes_the_agent_ticket(self):
        ticket = {"number": 7, "key": "MOB-12", "summary": "Add a toggle"}
        body = render.pr_body({"summary": "Done."}, ticket, "https://ecosia.atlassian.net")
        self.assertTrue(body.startswith("Closes #7: Add a toggle (Jira: [MOB-12](https://ecosia.atlassian.net/browse/MOB-12))"))


if __name__ == "__main__":
    unittest.main()
