#!/usr/bin/env python3
"""Keep MobileBoost Platform tests in step with the spec files in this folder.

The files are the source of truth: one Markdown file per Platform test, with a
header and the spec (the test's description on MobileBoost) as the body,
in <area>/<title>.md.

    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py check   # validate the files, offline
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py diff    # compare with MobileBoost
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py push    # create and update tests
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py pull    # write MobileBoost's tests to files
    python3 -I firefox-ios/Ecosia/acceptance-tests/sync.py env NAME...  # copy variables to MobileBoost

diff, push, pull and env read the API key from MOBILEBOOST_API_KEY (mb_live_...).
See README.md for the file format and what each command changes.
"""

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
TESTS_DIR = HERE
AREAS_DIR = HERE.parent.parent / "EcosiaUpgrade" / "test-plan" / "areas"
API = os.environ.get("MOBILEBOOST_API_URL", "https://api.mobileboost.io")
ROOT_FOLDER = "Upgrade test plan"

FIELDS = ("id", "title", "folder", "tags", "priority", "platforms")
REQUIRED = ("title", "folder")
PRIORITIES = {"P0", "P1", "P2", "P3"}
PLATFORMS = {"ios", "android"}
MAX_SPEC = 20000


class SpecError(Exception):
    pass


# ---------------------------------------------------------------- spec files

def parse(path):
    """A spec file as a dict: the header fields plus 'spec' and 'path'."""
    text = path.read_text(encoding="utf-8")
    match = re.match(r"---\n(.*?)\n---\n(.*)", text, re.S)
    if not match:
        raise SpecError(f"{path}: must start with a --- header block")
    test = {"path": path, "id": "", "tags": [], "priority": "", "platforms": []}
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


def flow_ids():
    """Every flow id heading in the test plan's area files, or None without a test plan.

    The test plan lives on the Firefox upgrade branch, so main has none to check against.
    """
    if not AREAS_DIR.is_dir():
        return None
    ids = set()
    for area in AREAS_DIR.glob("*.md"):
        ids.update(re.findall(r"^## ([a-z0-9-]+\.[a-z0-9.-]+)\s*$",
                              area.read_text(encoding="utf-8"), re.M))
    return ids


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
        in_plan = t.get("folder", "").split(" / ")[0] == ROOT_FOLDER
        if in_plan and flows is not None and t.get("title") not in flows:
            problems.append(f"{where}: '{t.get('title')}' is not a flow in the test plan")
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
    return {"id": t.get("id") or t.get("testId"), "title": t.get("title", ""),
            "folderId": t.get("folderId"), "tags": t.get("tags") or [],
            "priority": t.get("priority") or "", "platforms": sorted(only or []),
            "spec": (t.get("description") or "").strip()}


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
    if local["platforms"] and sorted(local["platforms"]) != remote["platforms"]:
        patch["onlyPlatforms"] = local["platforms"]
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
        body = {"title": t["title"], "description": t["spec"], "tags": t["tags"],
                "folderId": folders.get(t["folder"]) or api.create_folder(t["folder"], folders),
                "autoGenerate": not args.no_generate}
        if t["priority"]:
            body["priority"] = t["priority"]
        if t["platforms"]:
            body["onlyPlatforms"] = t["platforms"]
        created = api.call("POST", "/tests", body)
        t["id"] = created.get("testId") or created.get("id")
        t["path"].write_text(render(t), encoding="utf-8")
        print(f"created {t['title']} ({t['id']}); its id is now in {t['path'].name}")


def cmd_pull(args):
    api = api_from_env()
    folders = api.folders()
    names = {v: k for k, v in folders.items()}
    local = {}
    for path in TESTS_DIR.glob("*/*.md"):
        t = parse(path)
        local[t["id"]] = path
    count = 0
    for r in api.tests():
        folder = names.get(r["folderId"], "")
        if folder.split(" / ")[0] != args.root:
            continue
        area = folder.split(" / ")[-1].lower().replace(" ", "-")
        path = local.get(r["id"]) or TESTS_DIR / area / f"{r['title']}.md"
        test = {"id": r["id"], "title": r["title"], "folder": folder, "tags": r["tags"],
                "priority": r["priority"], "platforms": r["platforms"], "spec": r["spec"]}
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(render(test), encoding="utf-8")
        count += 1
    print(f"wrote {count} spec files from '{args.root}'")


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
