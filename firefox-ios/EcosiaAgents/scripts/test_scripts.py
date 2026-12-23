#!/usr/bin/env python3
"""Unit tests for the agent scripts. Run: python3 firefox-ios/EcosiaAgents/scripts/test_scripts.py"""

import base64
import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import claude_result  # noqa: E402
import guardrails  # noqa: E402
import issue  # noqa: E402
import key_check  # noqa: E402
import loop  # noqa: E402
import render  # noqa: E402
import tool_guard  # noqa: E402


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


class ToolGuardTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = os.path.realpath(temp.name) + "/work"
        os.mkdir(self.root)
        os.symlink("/etc", self.root + "/link")

    def allowed(self, tool, **data):
        try:
            tool_guard.check({"tool_name": tool, "tool_input": data, "cwd": self.root}, [self.root])
        except tool_guard.Refused:
            return False
        return True

    def test_allows_the_git_commands_the_skills_need(self):
        for command in (
                "git status --porcelain", "git diff origin/main...HEAD", "git diff --stat abc123...def456 -- firefox-ios",
                "git log --oneline -5 abc..def", "git log -n 3 --format='%h %s'", "git show HEAD:firefox-ios/A.swift",
                "git grep -n 'prefKey|foo$' -- '*.swift'", "git grep -nE -A 3 'a|/b'", "git add -A && git commit -q -m 'Fix `it`'",
                "git commit -m 'One' -m 'Two; $x & more\n\nlines'", 'git commit -m "Don\'t \\"quote\\""', "git rm --cached a.swift",
                "git restore --staged a.swift", "git merge-base origin/main HEAD", "git ls-files 'firefox-ios/*.swift'",
                f"git diff -- {self.root}/a.swift", "git --no-pager log -1", "git diff -U10 HEAD~1"):
            self.assertTrue(self.allowed("Bash", command=command), command)

    def test_refuses_commands_that_could_read_or_write_elsewhere(self):
        for command in (
                "cat /proc/self/environ", "env", "git diff --no-index /dev/null /proc/self/environ",
                "git diff --no-ind /dev/null x", "git diff /dev/null /proc/self/environ", "git diff ../../x y",
                "git grep -f /proc/self/environ", "git grep --no-index KEY", "git grep -Ocat x", "git grep -nf x",
                "git commit -F /proc/self/environ", "git commit --file=/proc/self/environ", "git commit -aF x",
                "git commit -t /proc/self/environ", "git commit --no-verify -m x", "git commit -n -m x", "git commit --amend -m x",
                "git log --output=/tmp/x", "git log --out=x", "git diff -O/proc/self/environ", "git -c core.pager=env log",
                "git -C / status", "git config alias.x '!env'", "git push", "git add --pathspec-from-file=/proc/self/environ",
                "git ls-files -X /proc/self/environ", "git status; env", "git status | cat", "git status && env",
                "git status & env", "git status\nenv", "git log > x", "git log < /proc/self/environ", "git commit -m $ANTHROPIC_API_KEY",
                'git commit -m "$ANTHROPIC_API_KEY"', 'git commit -m "`env`"', "git commit -m $(env)", "git diff .?/x",
                "git diff ~/x", "git diff -- ~root/x", "~/x", "git diff .{.,}/x", "git diff \\../x", 'git diff "..\\\n/x"', "GIT_PAGER=env git log",
                "git status '", "git show link/../../x", ""):
            self.assertFalse(self.allowed("Bash", command=command), command)

    def test_file_tools_stay_in_the_folders(self):
        self.assertTrue(self.allowed("Read", file_path=self.root + "/a.swift"))
        self.assertTrue(self.allowed("Grep", pattern="/proc", path="firefox-ios"))
        self.assertTrue(self.allowed("Glob", pattern="**/*.swift"))
        for path in ("/proc/self/environ", self.root + "/../x", self.root + "-other/x", "link/passwd", "~/.claude.json"):
            self.assertFalse(self.allowed("Read", file_path=path), path)
            self.assertFalse(self.allowed("Grep", pattern="x", path=path), path)
            self.assertFalse(self.allowed("Glob", pattern="*", path=path), path)
            self.assertFalse(self.allowed("Write", file_path=path, content="x"), path)
        for pattern in ("/proc/*/environ", "../*", "a/{..,b}/x", "~/*"):
            self.assertFalse(self.allowed("Glob", pattern=pattern), pattern)

    def test_unknown_tools_and_crashes_are_refused(self):
        self.assertFalse(self.allowed("WebFetch", url="https://example.com"))
        self.assertTrue(self.allowed("Task", prompt="x"))
        with mock.patch.dict(os.environ, {"TOOL_GUARD_DIRS": self.root}), contextlib.redirect_stderr(io.StringIO()):
            for event in ("not json", "[]", '{"tool_name": "Bash", "tool_input": {}}'):
                with mock.patch("sys.stdin", io.StringIO(event)):
                    self.assertEqual(tool_guard.main(), 2, event)


class KeyCheckTests(unittest.TestCase):
    KEY = "sk-ant-api03-" + "".join(chr(97 + i * 7 % 26) + str(i % 10) for i in range(47))

    def run_check(self, text, commit=None):
        with tempfile.TemporaryDirectory() as temp:
            path, args = temp + "/result.json", []
            with open(path, "w") as fh:
                fh.write(text)
            if commit is not None:
                def git(*words):
                    subprocess.run(["git", "-C", temp, "-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false",
                                    "-c", "core.hooksPath=/dev/null", *words], check=True, capture_output=True)
                git("init", "-q")
                git("commit", "-q", "--allow-empty", "-m", "base")
                git("tag", "base")
                with open(temp + "/a.swift", "w") as fh:
                    fh.write(commit[0])
                git("add", "a.swift")
                git("commit", "-q", "-m", commit[1])
                args = ["--commits", temp, "base..HEAD"]
            with mock.patch.dict(os.environ, {"ANTHROPIC_API_KEY": self.KEY}), contextlib.redirect_stdout(io.StringIO()) as out:
                code = key_check.main([path, *args])
            self.assertNotIn(self.KEY[13:33], out.getvalue())
            self.assertEqual(os.path.exists(path), code == 0)
            return code

    def test_clean_output_passes(self):
        self.assertEqual(self.run_check("The key sk-ant-api03- prefix is fine", ("let a = 1", "Add a")), 0)

    def test_finds_the_key_in_several_forms(self):
        for text in (self.KEY, self.KEY[30:60], self.KEY[::-1], self.KEY.encode().hex(),
                     base64.b64encode(self.KEY.encode()).decode(), base64.b64encode(b"x" + self.KEY.encode()).decode(),
                     base64.b64encode(b"KEY=" + self.KEY.encode()).decode()):
            self.assertEqual(self.run_check("a " + text + " b"), 1, text[:8])

    def test_finds_the_key_in_commits(self):
        self.assertEqual(self.run_check("ok", (self.KEY, "Add a")), 1)
        self.assertEqual(self.run_check("ok", ("let a = 1", "Add " + self.KEY)), 1)


if __name__ == "__main__":
    unittest.main()
