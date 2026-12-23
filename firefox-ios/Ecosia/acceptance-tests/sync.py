#!/usr/bin/env python3
"""Keep MobileBoost Platform tests in step with the spec files in this folder.

The files are the source of truth: one Markdown file per Platform test, with a
header and the spec (the test's description on MobileBoost) as the body,
in <area>/<title>.md.

    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py check   # validate the files, offline
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py diff    # compare with MobileBoost
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py push    # create and update tests
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py pull    # write MobileBoost's tests to files
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py select --tags smoke --build beta  # test ids to run
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py latest-build source=firebase branch=main  # newest iOS build
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py env NAME...  # copy variables to MobileBoost

diff, push, pull, env, latest-build and select --generated-only read the API key from MOBILEBOOST_API_KEY (mb_live_...).
See README.md for the file format and what each command changes.
"""

import argparse
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
TESTS_DIR = HERE
PLAN_DIR = HERE.parent.parent / "EcosiaUpgrade" / "test-plan"
PLAN_PATH = "firefox-ios/EcosiaUpgrade/test-plan"
API = os.environ.get("MOBILEBOOST_API_URL", "https://api.mobileboost.io")
ROOT_FOLDER = "iOS"

FIELDS = ("id", "title", "folder", "tags", "priority", "platforms", "locale", "start-on-older-version")
REQUIRED = ("title", "folder")
PRIORITIES = {"P0", "P1", "P2", "P3"}
PLATFORMS = {"ios", "android"}
MAX_SPEC = 20000
# Every test belongs to at least one category; a run selects on them (README "Categories").
CATEGORIES = ("upgrade", "chc", "smoke")
BETA_ONLY = "beta-only"   # needs the staging backend (test accounts): never runs on a production build
MANUAL = "manual"         # MobileBoost can't run it yet: kept as a spec, never selected
STALE_BUILD = timedelta(days=7)
REGIONS = {"de": "DE", "en": "US", "fr": "FR"}


class SpecError(Exception):
    pass


# ---------------------------------------------------------------- spec files

def parse(path):
    """A spec file as a dict: the header fields plus 'spec' and 'path'."""
    text = path.read_text(encoding="utf-8")
    match = re.match(r"---\n(.*?)\n---\n(.*)", text, re.S)
    if not match:
        raise SpecError(f"{path}: must start with a --- header block")
    test = {"path": path, "id": "", "tags": [], "priority": "", "platforms": [], "locale": "",
            "start-on-older-version": ""}
    for line in match.group(1).splitlines():
        key, sep, value = line.partition(":")
        key, value = key.strip(), value.strip()
        if not sep or key not in FIELDS:
            raise SpecError(f"{path}: unknown header line {line!r}")
        if key in ("tags", "platforms"):
            test[key] = [v.strip() for v in value.split(",") if v.strip()]
        else:
            test[key] = value
    test["spec"] = match.group(2).strip()
    return test


def render(test):
    """The file text for a test dict (the inverse of parse)."""
    lines = ["---"]
    for key in FIELDS:
        value = test.get(key) or ""
        if isinstance(value, list):
            value = ", ".join(value)
        if value or key in ("id",) + REQUIRED:
            lines.append(f"{key}: {value}".rstrip())
    lines.append("---")
    return "\n".join(lines) + "\n" + test["spec"].strip() + "\n"


def plan_texts():
    """The test plan's area and target files, or None without a test plan.

    The plan lives on the Firefox upgrade branch. Elsewhere, UPGRADE_TEST_PLAN_REF names a git ref
    to read it from (for example ecosia/upgrade/firefox); without one there is nothing to check.
    """
    if PLAN_DIR.is_dir():
        return [p.read_text(encoding="utf-8")
                for sub in ("areas", "targets") for p in sorted((PLAN_DIR / sub).glob("*.md"))]
    ref = os.environ.get("UPGRADE_TEST_PLAN_REF")
    if not ref:
        return None
    git = ["git", "-C", str(HERE)]
    names = subprocess.run(git + ["ls-tree", "--full-tree", "-r", "--name-only", ref, PLAN_PATH],
                           check=True, capture_output=True, text=True).stdout.split()
    return [subprocess.run(git + ["show", f"{ref}:{name}"], check=True, capture_output=True,
                           text=True).stdout
            for name in names if re.search(r"/(areas|targets)/[^/]+\.md$", name)]


def flow_ids():
    """Every flow id heading in the test plan, or None without a test plan."""
    texts = plan_texts()
    if texts is None:
        return None
    ids = set()
    for text in texts:
        ids.update(re.findall(r"^## ([a-z0-9-]+\.[a-z0-9.-]+)\s*$", text, re.M))
    return ids


def launch_params(test):
    """The MobileBoost launch parameters a spec's locale stands for (none for English)."""
    locale = test.get("locale")
    if not locale or locale == "en":
        return []
    region = REGIONS.get(locale, locale.upper())
    return [{"name": "AppleLanguages", "value": f"({locale})", "platforms": ["ios"]},
            {"name": "AppleLocale", "value": f"{locale}_{region}", "platforms": ["ios"]}]


def older_version(test):
    return test.get("start-on-older-version") == "yes"


def load(tests_dir=None, flows=None):
    """Parse and validate every spec file; raise SpecError listing all problems."""
    tests_dir = tests_dir or TESTS_DIR
    tests, problems = [], []
    for path in sorted(tests_dir.glob("*/*.md")):
        try:
            tests.append(parse(path))
        except SpecError as error:
            problems.append(str(error))
    flows = flow_ids() if flows is None else flows
    seen_ids, seen_titles = {}, {}
    for t in tests:
        where = t["path"].relative_to(tests_dir)
        for key in REQUIRED:
            if not t.get(key):
                problems.append(f"{where}: '{key}' is missing")
        if t.get("title") and t["path"].stem != t["title"]:
            problems.append(f"{where}: file name must be the title, '{t['title']}.md'")
        if t["priority"] and t["priority"] not in PRIORITIES:
            problems.append(f"{where}: priority must be one of P0-P3")
        bad = set(t["platforms"]) - PLATFORMS
        if bad:
            problems.append(f"{where}: unknown platforms {sorted(bad)}")
        if not t["spec"]:
            problems.append(f"{where}: the spec is empty")
        if len(t["spec"]) > MAX_SPEC:
            problems.append(f"{where}: the spec is over {MAX_SPEC} characters")
        if not set(t["tags"]) & set(CATEGORIES):
            problems.append(f"{where}: needs at least one of the tags {', '.join(CATEGORIES)}")
        if "upgrade" in t["tags"] and flows is not None and t.get("title") not in flows:
            problems.append(f"{where}: tagged upgrade, but '{t.get('title')}' is not a flow in the test plan")
        if "chc" in t["tags"] and BETA_ONLY in t["tags"]:
            problems.append(f"{where}: chc runs on the production build, so it can't be {BETA_ONLY}")
        if t["locale"] and not re.fullmatch(r"[a-z]{2}", t["locale"]):
            problems.append(f"{where}: locale must be a language code such as de")
        if t["start-on-older-version"] not in ("", "yes"):
            problems.append(f"{where}: start-on-older-version must be yes or left out")
        for key, seen in (("id", seen_ids), ("title", seen_titles)):
            if t.get(key) and t[key] in seen:
                problems.append(f"{where}: same {key} as {seen[t[key]]}")
            elif t.get(key):
                seen[t[key]] = where
    if problems:
        raise SpecError("\n".join(problems))
    return tests


# ---------------------------------------------------------------- API

class Api:
    def __init__(self, key, base=API):
        self.key, self.base = key, base.rstrip("/")

    def call(self, method, path, body=None):
        data = json.dumps(body).encode() if body is not None else None
        request = urllib.request.Request(
            self.base + path, data=data, method=method,
            headers={"Authorization": f"Bearer {self.key}",
                     "Content-Type": "application/json",
                     "User-Agent": "ecosia-ios-spec-sync"})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                raw = response.read()
        except urllib.error.HTTPError as error:
            detail = error.read().decode(errors="replace")[:500]
            raise SystemExit(f"{method} {path}: HTTP {error.code} {detail}")
        return json.loads(raw) if raw else {}

    def tests(self):
        return [normalise(t) for t in self.call("GET", "/tests").get("tests", [])]

    def generated_ids(self):
        """The ids of the tests that have generated code. MobileBoost rejects a whole run when one hasn't."""
        tests = self.call("GET", "/tests").get("tests", [])
        if tests and not any("codeFilePath" in t for t in tests):
            raise SystemExit("GET /tests no longer returns codeFilePath, so select can't tell which tests have code")
        return {t.get("id") or t.get("testId") for t in tests if t.get("codeFilePath")}

    def folders(self):
        """Folder path -> id."""
        body = self.call("GET", "/tests/folders")
        return {f["path"]: f.get("id") or f.get("folderId") for f in body.get("folders", [])}

    def create_folder(self, path, folders):
        parent = None
        for depth, name in enumerate(path.split(" / ")):
            sub = " / ".join(path.split(" / ")[:depth + 1])
            if sub not in folders:
                created = self.call("POST", "/tests/folders", {"name": name, "parentId": parent})
                folders[sub] = created.get("id") or created.get("folderId")
            parent = folders[sub]
        return parent


def normalise(t):
    """A test from the API in the shape the spec files use (folder still an id)."""
    only = t.get("onlyPlatforms")
    if only is None and isinstance(t.get("platforms"), dict):
        only = [p for p, state in t["platforms"].items() if not state.get("excluded")]
    params = [{"name": p.get("name"), "value": p.get("value"), "platforms": sorted(p.get("platforms") or [])}
              for p in t.get("launchParams") or []]
    return {"id": t.get("id") or t.get("testId"), "title": t.get("title", ""),
            "folderId": t.get("folderId"), "tags": t.get("tags") or [],
            "priority": t.get("priority") or "", "platforms": sorted(only or []),
            "launchParams": params, "startOnOlderVersion": bool(t.get("startOnOlderVersion")),
            "spec": (t.get("description") or "").strip()}


def _params_key(params):
    return sorted((p["name"], p["value"], tuple(sorted(p["platforms"]))) for p in params)


def _limit(platforms):
    """The platforms a test is restricted to. None and all of them both mean no restriction."""
    return [] if set(platforms) >= PLATFORMS else sorted(platforms)


def changes(local, remote, folder_id):
    """The PATCH fields that would make the remote test match the file."""
    patch = {}
    if local["title"] != remote["title"]:
        patch["title"] = local["title"]
    if local["spec"] != remote["spec"]:
        patch["description"] = local["spec"]
    if sorted(local["tags"]) != sorted(remote["tags"]):
        patch["tags"] = local["tags"]
    if (local["priority"] or None) != (remote["priority"] or None):
        patch["priority"] = local["priority"] or None
    if folder_id != remote["folderId"]:
        patch["folderId"] = folder_id
    if _limit(local["platforms"]) != _limit(remote["platforms"]):
        patch["onlyPlatforms"] = sorted(local["platforms"] or PLATFORMS)
    if _params_key(launch_params(local)) != _params_key(remote.get("launchParams") or []):
        patch["launchParams"] = launch_params(local)
    if older_version(local) != bool(remote.get("startOnOlderVersion")):
        patch["startOnOlderVersion"] = older_version(local)
    return patch


def spec_diff(old, new):
    import difflib
    return "".join(difflib.unified_diff(old.splitlines(True), new.splitlines(True),
                                        "mobileboost", "file", n=1))


# ---------------------------------------------------------------- commands

def compare(api, tests):
    """Print what differs; return (creates, updates, remote-only tests)."""
    remote = {t["id"]: t for t in api.tests()}
    folders = api.folders()
    names = {v: k for k, v in folders.items()}
    by_title = {r["title"]: r["id"] for r in remote.values()}
    creates, updates = [], []
    for t in tests:
        name = t["path"].relative_to(TESTS_DIR)
        if not t["id"] and t["title"] in by_title:
            # Created by an earlier push whose id was never committed: adopt it, don't duplicate.
            t["id"], t["adopted"] = by_title[t["title"]], True
            print(f"= {name}: no id in the file; matches {t['id']} by title")
        if not t["id"]:
            print(f"+ {name}: new test")
            creates.append(t)
            continue
        if t["id"] not in remote:
            raise SystemExit(f"{name}: id {t['id']} is not on MobileBoost; clear it to create the test anew")
        r = remote[t["id"]]
        patch = changes(t, r, folders.get(t["folder"], f"<new folder {t['folder']}>"))
        for key, value in patch.items():
            if key == "description":
                print(f"~ {name}: spec\n{spec_diff(r['spec'], value)}")
            elif key == "folderId":
                print(f"~ {name}: folder {names.get(r['folderId'])!r} -> {t['folder']!r}")
            else:
                print(f"~ {name}: {key} {r.get(key, r.get('platforms'))!r} -> {value!r}")
        if patch or t.get("adopted"):
            updates.append((t, patch))
    known = {t["id"] for t in tests}
    managed = {i for p, i in folders.items() if p.split(" / ")[0] == ROOT_FOLDER}
    orphans = [r for r in remote.values() if r["folderId"] in managed and r["id"] not in known]
    for r in orphans:
        print(f"? {r['title']} ({r['id']}): on MobileBoost only; `pull` writes it to a file")
    return creates, updates, orphans


def cmd_check(_args):
    tests = load()
    print(f"{len(tests)} spec files OK")


def cmd_diff(args):
    creates, updates, orphans = compare(api_from_env(), load())
    total = len(creates) + len(updates) + len(orphans)
    print(f"{len(creates)} to create, {len(updates)} to update, {len(orphans)} only on MobileBoost")
    return 1 if total and args.exit_code else 0


def cmd_push(args):
    api = api_from_env()
    tests = load()
    creates, updates, _ = compare(api, tests)
    folders = api.folders()
    for t, patch in updates:
        if "folderId" in patch and patch["folderId"] not in folders.values():
            patch["folderId"] = api.create_folder(t["folder"], folders)
        if t.get("adopted"):
            t["path"].write_text(render(t), encoding="utf-8")
            print(f"wrote id {t['id']} to {t['path'].name}")
        if not patch:
            continue
        body = dict(patch, testId=t["id"])
        if "description" in patch:
            body["autoGenerate"] = not args.no_generate
        api.call("PATCH", "/tests", body)
        print(f"updated {t['title']}")
    for t in creates:
        # MobileBoost's POST /tests is the legacy no-code endpoint: it wants "commands" and refuses
        # a Platform test (HTTP 422, 2026-12-18). Create new tests with the MobileBoost MCP tool
        # platform_create_test (the same fields), then write their ids into the files.
        print(f"not created {t['title']}: create it with MobileBoost's platform_create_test, "
              f"then put its id in {t['path'].relative_to(TESTS_DIR)}")


def cmd_pull(args):
    api = api_from_env()
    folders = api.folders()
    names = {v: k for k, v in folders.items()}
    local = {}
    for path in TESTS_DIR.glob("*/*.md"):
        t = parse(path)
        local[t["id"]] = path
    pulled = {}
    for r in api.tests():
        folder = names.get(r["folderId"], "")
        if folder.split(" / ")[0] != args.root:
            continue
        area = folder.split(" / ")[-1].lower().replace(" ", "-")
        # The file is named after the title, so a test renamed on MobileBoost moves to a new file.
        path = (local[r["id"]].parent if r["id"] in local else TESTS_DIR / area) / f"{r['title']}.md"
        languages = [p["value"] for p in r["launchParams"] if p["name"] == "AppleLanguages"]
        test = {"id": r["id"], "title": r["title"], "folder": folder, "tags": r["tags"],
                "priority": r["priority"], "platforms": _limit(r["platforms"]),
                "locale": languages[0].strip("()") if languages else "",
                "start-on-older-version": "yes" if r["startOnOlderVersion"] else "",
                "spec": r["spec"]}
        if path in pulled:
            raise SystemExit(f"two tests are titled {r['title']}: {pulled[path]['id']} and {r['id']}")
        pulled[path] = test
    ids = {test["id"] for test in pulled.values()}
    for path, test in pulled.items():
        owner = parse(path)["id"] if path.exists() else ""
        if owner and owner not in ids:
            raise SystemExit(f"{path.relative_to(TESTS_DIR)} belongs to {owner}, but {test['id']} now has that title")
    for test_id in ids & set(local):
        if local[test_id] not in pulled:
            local[test_id].unlink()
    for path, test in pulled.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(render(test), encoding="utf-8")
    print(f"wrote {len(pulled)} spec files from '{args.root}'")


def select(tests, tags, build, generated=None):
    """The ids of the tests a run of these tags runs on this build ('beta' or 'production').

    With 'generated', the ids of the tests that have generated code, the others are left out."""
    chosen, skipped = [], []
    for t in tests:
        if not set(t["tags"]) & set(tags) or MANUAL in t["tags"]:
            continue
        if build == "production" and BETA_ONLY in t["tags"]:
            skipped.append(f"{t['title']} ({BETA_ONLY})")
        elif not t["id"]:
            skipped.append(f"{t['title']} (not on MobileBoost yet)")
        elif generated is not None and t["id"] not in generated:
            skipped.append(f"{t['title']} (no generated code yet)")
        else:
            chosen.append(t["id"])
    return chosen, skipped


def cmd_select(args):
    tags = [tag.strip() for tag in args.tags.split(",") if tag.strip()]
    generated = api_from_env().generated_ids() if args.generated_only else None
    chosen, skipped = select(load(), tags, args.build, generated)
    for reason in skipped:
        print(f"skipped {reason}", file=sys.stderr)
    if not chosen:
        raise SystemExit(f"no test to run for tags {', '.join(tags)} on a {args.build} build")
    print(",".join(chosen))


def latest_build(api, wanted, page=100, pages=5):
    """The newest iOS build whose upload metadata has all of 'wanted', or None. GET /builds is newest first."""
    for number in range(pages):
        builds = api.call("GET", f"/builds?limit={page}&offset={number * page}")
        for build in builds:
            metadata = build.get("metadata") or {}
            if build.get("platform") == "ios" and all(metadata.get(k) == v for k, v in wanted.items()):
                return build
        if len(builds) < page:
            break
    return None


def cmd_latest_build(args):
    if any("=" not in pair for pair in args.metadata):
        raise SystemExit("metadata must look like key=value")
    build = latest_build(api_from_env(), dict(pair.split("=", 1) for pair in args.metadata))
    if not build:
        raise SystemExit(f"no iOS build on MobileBoost with {' '.join(args.metadata)}")
    commit = (build.get("metadata") or {}).get("commit", "unknown commit")
    print(f"{build['appVersionName']} ({build['appVersionCode']}), {commit}, uploaded {build['createdAt']}",
          file=sys.stderr)
    # CircleCI's upload never fails a deployment, so an old build is the only sign that it stopped working.
    uploaded = datetime.fromisoformat(build["createdAt"].replace("Z", "+00:00"))
    if datetime.now(timezone.utc) - uploaded.replace(tzinfo=uploaded.tzinfo or timezone.utc) > STALE_BUILD:
        print(f"::warning::The newest build is more than {STALE_BUILD.days} days old; is the upload still working?",
              file=sys.stderr)
    print(build["id"])


def cmd_env(args):
    """Copy each named environment variable to a MobileBoost variable of the same name."""
    missing = [name for name in args.names if not os.environ.get(name)]
    if missing:
        raise SystemExit(f"not set, so nothing was copied: {', '.join(missing)}")
    api = api_from_env()
    listed = api.call("GET", "/settings/env-vars")
    existing = {v["key"].upper(): v["id"]
                for v in (listed.get("variables", []) if isinstance(listed, dict) else listed)}
    for name in args.names:
        value = os.environ[name]
        if name.upper() in existing:
            api.call("PUT", f"/settings/env-vars/{existing[name.upper()]}", {"value": value})
            print(f"updated {name}")
        else:
            api.call("POST", "/settings/env-vars", {"key": name, "value": value})
            print(f"created {name}")


def api_from_env():
    key = os.environ.get("MOBILEBOOST_API_KEY")
    if not key:
        raise SystemExit("MOBILEBOOST_API_KEY is not set")
    return Api(key)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("check", help="validate the spec files, offline").set_defaults(run=cmd_check)
    diff = sub.add_parser("diff", help="show how MobileBoost differs from the files")
    diff.add_argument("--exit-code", action="store_true", help="exit 1 when anything differs")
    diff.set_defaults(run=cmd_diff)
    push = sub.add_parser("push", help="create and update tests to match the files")
    push.add_argument("--no-generate", action="store_true",
                      help="don't regenerate the automation when a spec changes")
    push.set_defaults(run=cmd_push)
    pull = sub.add_parser("pull", help="write MobileBoost's tests under a folder to files")
    pull.add_argument("--root", default=ROOT_FOLDER, help=f"top-level folder (default '{ROOT_FOLDER}')")
    pull.set_defaults(run=cmd_pull)
    pick = sub.add_parser("select", help="print the ids of the tests a run selects, comma-separated")
    pick.add_argument("--tags", required=True, help="comma-separated; a test runs if it has any of them")
    pick.add_argument("--build", choices=("beta", "production"), default="beta",
                      help=f"a production build leaves out {BETA_ONLY} tests")
    pick.add_argument("--generated-only", action="store_true",
                      help="ask MobileBoost, and leave out tests without generated code")
    pick.set_defaults(run=cmd_select)
    latest = sub.add_parser("latest-build", help="print the id of the newest iOS build with this upload metadata")
    latest.add_argument("metadata", nargs="+", metavar="KEY=VALUE")
    latest.set_defaults(run=cmd_latest_build)
    env = sub.add_parser("env", help="copy environment variables to MobileBoost, by name")
    env.add_argument("names", nargs="+", metavar="NAME")
    env.set_defaults(run=cmd_env)
    args = parser.parse_args(argv)
    try:
        return args.run(args) or 0
    except SpecError as error:
        print(error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
