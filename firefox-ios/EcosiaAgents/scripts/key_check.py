#!/usr/bin/env python3
"""Fails when an agent's output holds the Anthropic key, before any of it leaves the job.

  key_check.py FILE... [--commits REPO RANGE]

Reads the key from ANTHROPIC_API_KEY and looks for pieces of it, also reversed or encoded as hex or
base64, in the files and in every object the commits add (contents, file names, messages). When it
finds one it deletes the files, so that a later step can't upload them. It can't catch every
disguise: tool_guard.py is what keeps the key out of the agent's reach.
"""

import argparse
import base64
import os
import subprocess
import sys

PIECE = 20


def forms(key):
    raw = key.encode()
    yield raw
    yield raw[::-1]
    yield raw.hex().encode()
    yield raw.hex().upper().encode()
    for shift in range(3):
        encoded = base64.b64encode(b"\0" * shift + raw).rstrip(b"=")[4 if shift else 0:-2]
        yield encoded
        yield encoded.translate(bytes.maketrans(b"+/", b"-_"))


def pieces(key):
    return {form[i:i + PIECE] for form in forms(key) for i in range(len(form) - PIECE + 1)}


def holds(data, wanted):
    return any(piece in data for piece in wanted)


def new_objects(repo, commit_range):
    git = ["git", "-C", repo]
    listed = subprocess.run(git + ["rev-list", "--objects", commit_range], check=True, capture_output=True).stdout
    names = b"\n".join(line.split(b" ", 1)[0] for line in listed.splitlines())
    contents = subprocess.run(git + ["cat-file", "--batch"], input=names + b"\n", check=True, capture_output=True).stdout
    return listed + contents


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("files", nargs="+")
    parser.add_argument("--commits", nargs=2, metavar=("REPO", "RANGE"))
    args = parser.parse_args(argv)
    key = os.environ.get("ANTHROPIC_API_KEY", "").strip()
    if len(key) < PIECE:
        print("::error::ANTHROPIC_API_KEY is missing, so the output can't be checked for it")
        return 1
    # Every key starts the same way (sk-ant-api03-), so that part alone proves nothing.
    wanted = pieces(key[13:] if key.startswith("sk-ant-") and len(key) >= 13 + PIECE else key)
    found = []
    for path in args.files:
        with open(path, "rb") as fh:
            if holds(fh.read(), wanted):
                found.append(os.path.basename(path))
    if args.commits and holds(new_objects(*args.commits), wanted):
        found.append("the commits")
    if found:
        for path in args.files:
            os.remove(path)
        print(f"::error::The agent's output holds the Anthropic API key ({', '.join(found)}), so nothing is "
              "published. Rotate the key.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
