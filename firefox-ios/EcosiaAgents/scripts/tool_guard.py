#!/usr/bin/env python3
"""Claude Code PreToolUse hook for the Implementer and the Code Reviewer (.github/actions/run-claude).

The agents read text written by others while their process holds the Anthropic key, and on Linux any
file reader can open a process's environment under /proc. So this refuses, with exit code 2:

  - a file tool that leaves the folders in TOOL_GUARD_DIRS (one per line), also through a symlink;
  - a shell command other than plain git commands with the subcommands and options listed below.
    Options are an allow-list because git accepts any unambiguous shortening of a forbidden one, and
    `git diff --no-index`, `git grep -f` or `git commit -F` read files outside the repository.
"""

import json
import os
import re
import shlex
import sys

PATH_KEYS = ("file_path", "path", "notebook_path")
NO_PATH_TOOLS = {"Task", "Agent", "TodoWrite"}
FILE_TOOLS = {"Read", "Grep", "Glob", "Edit", "Write", "MultiEdit"}

# Per subcommand: single-letter flags, long options (a trailing = allows a value), and options whose
# value is free text rather than a path, either attached or as the next argument.
DIFF = ("pwbuszMCDWRi", {
    "--stat", "--stat=", "--numstat", "--shortstat", "--dirstat", "--summary", "--name-only", "--name-status",
    "--cached", "--staged", "--patch", "--no-patch", "--unified=", "--check", "--diff-filter=", "--find-renames",
    "--find-renames=", "--find-copies", "--no-renames", "--ignore-all-space", "--ignore-space-change",
    "--ignore-blank-lines", "--function-context", "--word-diff", "--minimal", "--patience", "--histogram",
    "--no-color", "--color=", "--no-ext-diff", "--no-textconv", "--quiet", "--exit-code", "--merge-base",
    "--pickaxe-regex", "--pickaxe-all", "--abbrev", "--abbrev=", "--full-index", "--relative"}, {"-S", "-G", "-U"})
LOG = (DIFF[0] + "gEFPm", DIFF[1] | {
    "--oneline", "--max-count=", "--skip=", "--format=", "--pretty", "--pretty=", "--graph", "--decorate",
    "--decorate=", "--no-decorate", "--all", "--branches", "--remotes", "--tags", "--reverse", "--first-parent",
    "--no-merges", "--merges", "--author=", "--committer=", "--grep=", "--since=", "--until=", "--after=",
    "--before=", "--follow", "--date=", "--abbrev-commit", "--no-abbrev-commit", "--topo-order", "--date-order",
    "--left-right", "--cherry-pick", "--regexp-ignore-case", "--fixed-strings", "--extended-regexp"},
    DIFF[2] | {"-n", "-L"})
GIT = {
    "diff": DIFF,
    "log": LOG,
    "show": LOG,
    "status": ("sbzu", {"--short", "--branch", "--porcelain", "--porcelain=", "--untracked-files",
                        "--untracked-files=", "--ignored", "--long"}, set()),
    "grep": ("niIlLcwvEFGPhHopqWaz", {
        "--line-number", "--ignore-case", "--files-with-matches", "--name-only", "--files-without-match", "--count",
        "--word-regexp", "--invert-match", "--extended-regexp", "--fixed-strings", "--perl-regexp", "--cached",
        "--untracked", "--heading", "--break", "--show-function", "--function-context", "--and", "--or", "--not",
        "--all-match", "--context=", "--after-context=", "--before-context=", "--max-depth=", "--max-count=",
        "--no-color", "--color=", "--quiet", "--only-matching", "--column", "--full-name"},
        {"-e", "-A", "-B", "-C", "-m"}),
    "ls-files": ("cdmostuvz", {"--cached", "--deleted", "--modified", "--others", "--stage", "--exclude-standard",
                               "--full-name", "--error-unmatch"}, set()),
    "merge-base": ("a", {"--all", "--is-ancestor", "--fork-point", "--octopus"}, set()),
    "rev-parse": ("q", {"--short", "--short=", "--verify", "--abbrev-ref", "--show-toplevel", "--show-prefix",
                        "--quiet", "--is-inside-work-tree"}, set()),
    "add": ("AuvnNf", {"--all", "--update", "--verbose", "--dry-run", "--intent-to-add"}, set()),
    "rm": ("rfqn", {"--cached", "--quiet", "--dry-run", "--force"}, set()),
    "mv": ("fkvn", {"--force", "--verbose", "--dry-run"}, set()),
    # Not -n: for commit it means --no-verify.
    "commit": ("aqv", {"--all", "--quiet", "--verbose", "--message="}, {"-m", "--message"}),
    "restore": ("SWq", {"--staged", "--worktree", "--quiet", "--source="}, {"-s"}),
}


class Refused(Exception):
    pass


def inside(path, roots, cwd):
    real = os.path.realpath(os.path.join(cwd, path))
    return any(real == root or real.startswith(root + os.sep) for root in roots)


def split_command(command):
    """Splits on && and refuses everything else the shell would act on."""
    quote, segments, start, i = None, [], 0, 0
    while i < len(command):
        c = command[i]
        if quote == "'":
            quote = None if c == "'" else quote
        elif quote == '"':
            if c in "$`":
                raise Refused("$ and backticks run code inside double quotes; use single quotes for literal text")
            if c == "\\":
                if command[i + 1:i + 2] not in ('"', "\\"):
                    raise Refused("inside double quotes only \\\" and \\\\ may be escaped; use single quotes")
                i += 1
            elif c == '"':
                quote = None
        elif c in "'\"":
            quote = c
        elif command.startswith("&&", i):
            segments.append(command[start:i])
            i += 1
            start = i + 1
        elif c in ";|&<>$`\\(){}*?[#\n\r" or (c == "~" and command[i - 1:i].strip() == ""):
            raise Refused(f"{c!r} is not allowed outside quotes: no pipes, redirects, variables or unquoted globs")
        i += 1
    if quote:
        raise Refused("unbalanced quotes")
    return segments + [command[start:]]


def check_path(arg, roots, cwd):
    if arg.startswith("/") and not inside(arg, roots, cwd):
        raise Refused(f"{arg} is outside the work tree")
    if ".." in re.split(r"[/:]", arg):
        raise Refused(f"{arg} leaves the current folder")


def check_git(segment, roots, cwd):
    try:
        words = shlex.split(segment)
    except ValueError as err:
        raise Refused(str(err)) from err
    if words[:1] != ["git"]:
        raise Refused("only git commands are allowed; use Read, Grep and Glob to look at files")
    words = [w for i, w in enumerate(words) if not (i == 1 and w == "--no-pager")]
    sub = words[1] if len(words) > 1 else ""
    if sub not in GIT:
        raise Refused(f"git {sub} is not allowed; allowed: {', '.join(GIT)}")
    flags, longs, texts = GIT[sub]
    options, i = True, 2
    while i < len(words):
        word = words[i]
        i += 1
        if options and word == "--":
            options = False
        elif options and word.startswith("-") and word != "-":
            if word in texts:
                i += 1  # its value is free text
            elif word.startswith("--"):
                name, equals, _ = word.partition("=")
                if name + equals not in longs:
                    raise Refused(f"git {sub} {name} is not allowed")
            elif word[:2] in texts or (sub in ("log", "show") and word[1:].isdigit()):
                pass
            elif sub in ("diff", "log", "show") and re.fullmatch(r"-[MCU]\d+%?", word):
                pass
            elif sub == "commit" and re.fullmatch(r"-[aqv]+m", word):
                i += 1
            elif not all(letter in flags for letter in word[1:]):
                raise Refused(f"git {sub} {word} is not allowed")
        else:
            check_path(word, roots, cwd)


def check(event, roots):
    tool, data = event.get("tool_name"), event.get("tool_input") or {}
    cwd = event.get("cwd") or os.getcwd()
    if tool == "Bash":
        if not inside(cwd, roots, cwd):
            raise Refused("the shell left the work tree")
        for segment in split_command(data["command"].strip()):
            check_git(segment, roots, cwd)
    elif tool in FILE_TOOLS:
        for key in PATH_KEYS:
            if data.get(key) and not inside(os.path.expanduser(data[key]), roots, cwd):
                raise Refused(f"{data[key]} is outside the folders you may use")
        pattern = data.get("pattern", "") if tool == "Glob" else ""
        if pattern.startswith("~") or ".." in re.split(r"[/{},]", pattern) or (
                "/" in pattern and os.path.isabs(pattern)
                and not inside(re.split(r"[*?\[{]", pattern)[0], roots, cwd)):
            raise Refused(f"{pattern} is outside the folders you may use")
    elif tool not in NO_PATH_TOOLS:
        raise Refused(f"the tool {tool} is not allowed")


def main():
    # Any other exit code than 2 would let the call through, so a crash must refuse too.
    try:
        roots = [os.path.realpath(d) for d in os.environ["TOOL_GUARD_DIRS"].splitlines() if d.strip()]
        check(json.load(sys.stdin), roots)
    except Refused as why:
        print(f"Refused: {why}.", file=sys.stderr)
        return 2
    except Exception as err:  # pylint: disable=broad-except
        print(f"Refused: the tool guard failed ({type(err).__name__}).", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
