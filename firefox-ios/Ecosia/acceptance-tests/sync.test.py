#!/usr/bin/env python3
"""Tests for sync.py. Run: python3 -I firefox-ios/Ecosia/acceptance-tests/sync.test.py"""

import io
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from datetime import datetime, timedelta, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import sync  # noqa: E402

SPEC = """---
id: abc
title: search.from-address-bar
folder: iOS / Search
tags: search, upgrade, smoke
priority: P1
platforms: ios
---
Source: the plan.

## Steps
1. Goal: search.
"""


def remote(**overrides):
    test = {"id": "abc", "title": "search.from-address-bar", "folderId": "F1",
            "tags": ["search", "upgrade", "smoke"], "priority": "P1",
            "platforms": ["ios"], "spec": "Source: the plan.\n\n## Steps\n1. Goal: search."}
    test.update(overrides)
    return test


class FakeApi:
    def __init__(self, tests, folders):
        self._tests, self._folders, self.calls = tests, folders, []

    def tests(self):
        return self._tests

    def folders(self):
        return dict(self._folders)

    def call(self, method, path, body=None):
        self.calls.append((method, path, body))
        return {"testId": "new1"} if (method, path) == ("POST", "/tests") else {}

    create_folder = sync.Api.create_folder


class SpecFiles(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())

    def write(self, rel, text):
        path = self.dir / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def test_parse_render_round_trip(self):
        path = self.write("search/search.from-address-bar.md", SPEC)
        self.assertEqual(sync.render(sync.parse(path)), SPEC)

    def test_load_accepts_a_valid_file(self):
        self.write("search/search.from-address-bar.md", SPEC)
        tests = sync.load(self.dir, flows={"search.from-address-bar"})
        self.assertEqual(tests[0]["tags"], ["search", "upgrade", "smoke"])

    def test_load_reports_every_problem(self):
        self.write("a/wrong-name.md", SPEC.replace("P1", "P9"))
        self.write("b/x.md", "no header")
        with self.assertRaises(sync.SpecError) as raised:
            sync.load(self.dir, flows=set())
        message = str(raised.exception)
        for needle in ("--- header", "file name must be", "P0-P3", "tagged upgrade, but"):
            self.assertIn(needle, message)

    def test_load_rejects_duplicate_ids(self):
        self.write("a/search.from-address-bar.md", SPEC)
        self.write("b/search.other.md", SPEC.replace("title: search.from-address-bar", "title: search.other"))
        with self.assertRaises(sync.SpecError) as raised:
            sync.load(self.dir, flows={"search.from-address-bar", "search.other"})
        self.assertIn("same id", str(raised.exception))

    def test_tests_not_tagged_upgrade_need_no_flow(self):
        self.write("x/checkout.md", SPEC.replace("search.from-address-bar", "checkout")
                   .replace("tags: search, upgrade, smoke", "tags: search, smoke"))
        self.assertEqual(len(sync.load(self.dir, flows=set())), 1)

    def test_flows_are_not_checked_without_the_test_plan(self):
        # The test plan lives on the Firefox upgrade branch, not on main.
        self.write("search/search.not-in-any-plan.md",
                   SPEC.replace("search.from-address-bar", "search.not-in-any-plan"))
        with mock.patch.object(sync, "PLAN_DIR", self.dir / "no-test-plan"), \
                mock.patch.dict(sync.os.environ, {}, clear=True):
            self.assertEqual(len(sync.load(self.dir)), 1)

    def test_a_test_needs_a_category(self):
        self.write("search/search.from-address-bar.md",
                   SPEC.replace("tags: search, upgrade, smoke", "tags: search"))
        with self.assertRaises(sync.SpecError) as raised:
            sync.load(self.dir, flows={"search.from-address-bar"})
        self.assertIn("needs at least one of the tags", str(raised.exception))

    def test_a_new_file_needs_an_id(self):
        # push can't create tests, so without this a new spec would merge without one.
        self.write("search/search.from-address-bar.md", SPEC.replace("id: abc", "id:"))
        with self.assertRaises(sync.SpecError) as raised:
            sync.load(self.dir, flows={"search.from-address-bar"})
        self.assertIn("'id' is missing", str(raised.exception))

    def test_locale_and_older_version_round_trip(self):
        text = SPEC.replace("platforms: ios\n", "platforms: ios\nlocale: de\nstart-on-older-version: yes\n")
        path = self.write("search/search.from-address-bar.md", text)
        test = sync.parse(path)
        self.assertEqual(sync.render(test), text)
        self.assertEqual(sync.launch_params(test)[1]["value"], "de_DE")
        self.assertTrue(sync.older_version(test))


class SharedText(unittest.TestCase):
    def setUp(self):
        shared = Path(tempfile.mkdtemp())
        (shared / "cookies.txt").write_text("- Reject cookies.\n", encoding="utf-8")
        patcher = mock.patch.object(sync, "SHARED_DIR", shared)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_expand_and_collapse(self):
        self.assertEqual(sync.expand("a\n{{cookies}}\nb"), "a\n- Reject cookies.\nb")
        self.assertEqual(sync.collapse("a\n- Reject cookies.\nb"), "a\n{{cookies}}\nb")

    def test_push_compares_the_expanded_spec(self):
        path = Path(tempfile.mkdtemp()) / "search.from-address-bar.md"
        path.write_text(SPEC.replace("1. Goal: search.", "{{cookies}}"), encoding="utf-8")
        same = remote(spec="Source: the plan.\n\n## Steps\n- Reject cookies.")
        self.assertEqual(sync.changes(sync.parse(path), same, "F1"), {})

    def test_an_unknown_name_is_a_problem(self):
        folder = Path(tempfile.mkdtemp())
        (folder / "search").mkdir()
        (folder / "search/search.from-address-bar.md").write_text(SPEC + "{{typo}}\n", encoding="utf-8")
        with self.assertRaises(sync.SpecError) as raised:
            sync.load(folder, flows={"search.from-address-bar"})
        self.assertIn("no shared text named typo", str(raised.exception))


class Changes(unittest.TestCase):
    def setUp(self):
        path = Path(tempfile.mkdtemp()) / "search.from-address-bar.md"
        path.write_text(SPEC, encoding="utf-8")
        self.local = sync.parse(path)

    def test_no_changes_when_equal(self):
        self.assertEqual(sync.changes(self.local, remote(), "F1"), {})

    def test_tag_order_is_ignored(self):
        self.assertEqual(sync.changes(self.local, remote(tags=["smoke", "search", "upgrade"]), "F1"), {})

    def test_each_field(self):
        patch = sync.changes(self.local, remote(title="old", spec="old", tags=[], priority=None,
                                                folderId="F2", platforms=["android", "ios"]), "F1")
        self.assertEqual(set(patch), {"title", "description", "tags", "priority", "folderId", "onlyPlatforms"})

    def test_locale_becomes_launch_params(self):
        self.local["locale"] = "de"
        patch = sync.changes(self.local, remote(), "F1")
        self.assertEqual([p["name"] for p in patch["launchParams"]], ["AppleLanguages", "AppleLocale"])
        self.assertEqual(sync.changes(self.local, remote(launchParams=patch["launchParams"]), "F1"), {})

    def test_older_version(self):
        self.local["start-on-older-version"] = "yes"
        self.assertEqual(sync.changes(self.local, remote(), "F1"), {"startOnOlderVersion": True})

    def test_no_platforms_means_every_platform(self):
        self.local["platforms"] = []
        self.assertEqual(sync.changes(self.local, remote(), "F1"), {"onlyPlatforms": ["android", "ios"]})
        for everywhere in ([], ["android", "ios"]):
            self.assertEqual(sync.changes(self.local, remote(platforms=everywhere), "F1"), {})

    def test_normalise_reads_excluded_platforms(self):
        api_test = {"id": "abc", "platforms": {"ios": {"excluded": False}, "android": {"excluded": True}}}
        self.assertEqual(sync.normalise(api_test)["platforms"], ["ios"])


class Push(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        for name, value in (("TESTS_DIR", self.dir),
                            ("flow_ids", lambda: {"search.from-address-bar", "search.new"})):
            patcher = mock.patch.object(sync, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def run_push(self, files, tests, folders):
        for rel, text in files.items():
            path = self.dir / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        api = FakeApi(tests, folders)
        with mock.patch.object(sync, "api_from_env", lambda: api), redirect_stdout(io.StringIO()):
            sync.cmd_push(SimpleNamespace(no_generate=False))
        return api.calls

    def test_nothing_to_do(self):
        calls = self.run_push({"s/search.from-address-bar.md": SPEC}, [remote()],
                              {"iOS / Search": "F1"})
        self.assertEqual(calls, [])

    def test_spec_change_patches_and_regenerates(self):
        calls = self.run_push({"s/search.from-address-bar.md": SPEC}, [remote(spec="old")],
                              {"iOS / Search": "F1"})
        self.assertEqual(calls[0][:2], ("PATCH", "/tests"))
        self.assertEqual(calls[0][2]["testId"], "abc")
        self.assertTrue(calls[0][2]["autoGenerate"])

    def test_missing_folder_is_created_for_a_moved_test(self):
        text = SPEC.replace("iOS / Search", "iOS / Find")
        calls = self.run_push({"s/search.from-address-bar.md": text}, [remote()], {"iOS": "R"})
        self.assertEqual(calls[0], ("POST", "/tests/folders", {"name": "Find", "parentId": "R"}))


class Pull(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        patcher = mock.patch.object(sync, "TESTS_DIR", self.dir)
        patcher.start()
        self.addCleanup(patcher.stop)
        (self.dir / "search").mkdir()
        self.write("search.from-address-bar", "abc")

    def write(self, title, test_id):
        text = SPEC.replace("search.from-address-bar", title).replace("id: abc", f"id: {test_id}")
        (self.dir / "search" / f"{title}.md").write_text(text, encoding="utf-8")

    def pull(self, *tests):
        tests = [{"launchParams": [], "startOnOlderVersion": False, **t} for t in tests]
        api = FakeApi(tests, {"iOS": "F0", "iOS / Search": "F1", "iOS / ..": "UP", "iOS / a/b": "NESTED"})
        with mock.patch.object(sync, "api_from_env", lambda: api), redirect_stdout(io.StringIO()):
            sync.cmd_pull(SimpleNamespace(root="iOS"))
        return {p.name: sync.parse(p)["id"] for p in self.dir.glob("*/*.md")}

    def test_a_renamed_test_moves_its_file(self):
        self.assertEqual(self.pull(remote(title="search.renamed")), {"search.renamed.md": "abc"})

    def test_two_tests_can_swap_titles(self):
        self.write("search.other", "def")
        files = self.pull(remote(title="search.other"), remote(id="def"))
        self.assertEqual(files, {"search.other.md": "abc", "search.from-address-bar.md": "def"})

    def test_a_taken_name_changes_nothing(self):
        self.write("search.other", "def")
        for tests in ([remote(title="search.other")], [remote(title="search.new"), remote(id="x", title="search.new")]):
            with self.assertRaises(SystemExit):
                self.pull(*tests)
            self.assertEqual({p.name for p in self.dir.glob("*/*.md")}, {"search.from-address-bar.md", "search.other.md"})

    def test_a_path_outside_an_area_folder_changes_nothing(self):
        before = {p: p.read_text() for p in self.dir.rglob("*") if p.is_file()}
        outside = str(self.dir.parent / "escaped")
        for bad in ({"id": "x", "title": "../../escaped"}, {"id": "x", "title": outside}, {"id": "x", "title": "a/../b"},
                    {"title": "../../escaped"}, {"id": "x", "folderId": "UP"}, {"id": "x", "folderId": "NESTED"}):
            with self.assertRaises(SystemExit):
                self.pull(remote(title="search.renamed"), remote(**bad))
            self.assertEqual({p: p.read_text() for p in self.dir.rglob("*") if p.is_file()}, before)
        self.assertFalse(Path(outside + ".md").exists())

    def test_all_platforms_are_written_as_no_restriction(self):
        self.pull(remote(platforms=["android", "ios"]))
        self.assertEqual(sync.parse(self.dir / "search" / "search.from-address-bar.md")["platforms"], [])


class Select(unittest.TestCase):
    def tests(self):
        return [{"id": "a", "title": "a", "tags": ["smoke"]},
                {"id": "b", "title": "b", "tags": ["smoke", "beta-only"]},
                {"id": "c", "title": "c", "tags": ["smoke", "manual"]},
                {"id": "e", "title": "e", "tags": ["chc"]}]

    def test_beta_build_runs_beta_only_tests(self):
        self.assertEqual(sync.select(self.tests(), ["smoke"], "beta")[0], ["a", "b"])

    def test_production_build_leaves_them_out(self):
        chosen, skipped = sync.select(self.tests(), ["smoke"], "production")
        self.assertEqual(chosen, ["a"])
        self.assertIn("b (beta-only)", skipped)

    def test_any_tag_matches_and_manual_never_runs(self):
        self.assertEqual(sync.select(self.tests(), ["smoke", "chc"], "beta")[0], ["a", "b", "e"])

    def test_tests_without_generated_code_are_left_out_and_reported(self):
        chosen, skipped = sync.select(self.tests(), ["smoke"], "beta", {"a"})
        self.assertEqual(chosen, ["a"])
        self.assertIn("b (no generated code yet)", skipped)

    def generated_ids(self, tests):
        api = sync.Api("key")
        with mock.patch.object(api, "call", lambda method, path: {"tests": tests}):
            return api.generated_ids()

    def test_generated_ids_need_a_code_file(self):
        self.assertEqual(self.generated_ids([{"id": "a", "codeFilePath": "test_a.py"},
                                             {"testId": "b", "codeFilePath": None}, {"id": "c"}]), {"a"})

    def test_a_missing_code_file_field_is_an_error(self):
        with self.assertRaises(SystemExit):
            self.generated_ids([{"id": "a"}])


class BuildsApi:
    def __init__(self, builds):
        self.builds, self.paths = builds, []

    def call(self, method, path, body=None):
        self.paths.append(path)
        limit, offset = (int(part.split("=")[1]) for part in path.split("?")[1].split("&"))
        return self.builds[offset:offset + limit]


class LatestBuild(unittest.TestCase):
    wanted = {"source": "firebase", "branch": "main"}

    def build(self, id, metadata, platform="ios", days_old=0):
        # MobileBoost sends the date without a time zone.
        created = (datetime.now(timezone.utc) - timedelta(days=days_old)).strftime("%Y-%m-%dT%H:%M:%S")
        return {"id": id, "platform": platform, "metadata": metadata, "appVersionName": "12.8.0",
                "appVersionCode": "1", "createdAt": created}

    def run_command(self, builds):
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(sync, "api_from_env", lambda: BuildsApi(builds)), \
                redirect_stdout(out), redirect_stderr(err):
            sync.cmd_latest_build(SimpleNamespace(metadata=["source=firebase", "branch=main"]))
        return out.getvalue(), err.getvalue()

    def test_takes_the_newest_match(self):
        builds = [self.build("simulator", {"branch": "main"}), self.build("none", None),
                  self.build("android", self.wanted, "android"),
                  self.build("newest", {**self.wanted, "commit": "abc"}), self.build("older", self.wanted)]
        self.assertEqual(sync.latest_build(BuildsApi(builds), self.wanted)["id"], "newest")

    def test_looks_past_the_first_page(self):
        builds = [self.build(str(n), {}) for n in range(5)] + [self.build("match", self.wanted)]
        self.assertEqual(sync.latest_build(BuildsApi(builds), self.wanted, page=2)["id"], "match")

    def test_prints_only_the_id_and_warns_about_an_old_build(self):
        out, err = self.run_command([self.build("new", self.wanted)])
        self.assertEqual(out, "new\n")
        self.assertNotIn("::warning::", err)
        out, err = self.run_command([self.build("old", self.wanted, days_old=8)])
        self.assertEqual(out, "old\n")
        self.assertIn("::warning::", err)

    def test_no_match_is_an_error(self):
        with self.assertRaises(SystemExit):
            self.run_command([self.build("other", {})])


class EnvApi:
    def __init__(self, existing):
        self.existing, self.calls = existing, []

    def call(self, method, path, body=None):
        self.calls.append((method, path, body))
        return {"variables": self.existing} if method == "GET" else {"id": "new"}


class Env(unittest.TestCase):
    def run_env(self, names, environ, existing):
        api = EnvApi(existing)
        out = io.StringIO()
        with mock.patch.object(sync, "api_from_env", lambda: api), \
                mock.patch.dict(sync.os.environ, environ, clear=True), redirect_stdout(out):
            sync.cmd_env(SimpleNamespace(names=names))
        return api.calls, out.getvalue()

    def test_creates_a_missing_variable(self):
        calls, _ = self.run_env(["TEST_EMAIL"], {"TEST_EMAIL": "a@b.c"}, [])
        self.assertEqual(calls[1], ("POST", "/settings/env-vars", {"key": "TEST_EMAIL", "value": "a@b.c"}))

    def test_replaces_the_value_of_an_existing_variable(self):
        calls, _ = self.run_env(["TEST_PASSWORD"], {"TEST_PASSWORD": "s3cret"},
                                [{"id": "v1", "key": "test_password"}])
        self.assertEqual(calls[1], ("PUT", "/settings/env-vars/v1", {"value": "s3cret"}))

    def test_a_missing_value_changes_nothing(self):
        with self.assertRaises(SystemExit) as raised:
            self.run_env(["TEST_EMAIL", "TEST_PASSWORD"], {"TEST_EMAIL": "a@b.c"}, [])
        self.assertIn("TEST_PASSWORD", str(raised.exception))

    def test_never_prints_a_value(self):
        _, out = self.run_env(["TEST_PASSWORD"], {"TEST_PASSWORD": "s3cret"}, [])
        self.assertIn("TEST_PASSWORD", out)
        self.assertNotIn("s3cret", out)


class RepoSpecs(unittest.TestCase):
    def test_the_checked_in_specs_are_valid(self):
        self.assertTrue(sync.load(Path(__file__).resolve().parent))


if __name__ == "__main__":
    unittest.main()
