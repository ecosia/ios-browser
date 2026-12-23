#!/usr/bin/env python3
"""Extracts an agent's JSON result from a `claude -p --output-format stream-json` transcript.

  claude_result.py TRANSCRIPT --schema implement|fix|review|qa --out FILE

The agent's final message must end with one fenced ```json block (or be bare JSON). The result is
validated against the schema below and written to FILE. Exits 1 with a reason otherwise.
"""

import argparse
import json
import re
import sys

STATUS_VALUES = {
    "implement": {"implemented", "needs_input"},
    "fix": {"fixed", "no_changes", "needs_input"},
}
VERDICT_VALUES = {
    "review": {"pass", "block"},
    "qa": {"pass", "block", "inconclusive"},
}
REQUIRED = {
    "implement": {"status": str, "summary": str},
    "fix": {"status": str, "summary": str},
    "review": {"verdict": str, "summary": str, "blocking": list, "non_blocking": list},
    "qa": {"verdict": str, "summary": str, "blocking": list},
}
FENCED = re.compile(r"```json\s*\n(.*?)\n```", re.DOTALL)


def final_message(transcript_lines):
    result = None
    for line in transcript_lines:
        line = line.strip()
        if not line:
            continue
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        if event.get("type") == "result":
            result = event
    if result is None:
        raise ValueError("the transcript has no result event; the run did not finish")
    if result.get("subtype") != "success":
        raise ValueError(f"the run ended with {result.get('subtype')} after {result.get('num_turns')} turns")
    return result.get("result") or ""


def parse(text, schema):
    blocks = FENCED.findall(text)
    candidate = blocks[-1] if blocks else text.strip()
    try:
        data = json.loads(candidate)
    except json.JSONDecodeError as err:
        raise ValueError(f"the final message holds no valid JSON result: {err}") from err
    if not isinstance(data, dict):
        raise ValueError("the JSON result is not an object")
    for key, kind in REQUIRED[schema].items():
        if not isinstance(data.get(key), kind):
            raise ValueError(f"the JSON result needs '{key}' as {kind.__name__}")
    if schema in STATUS_VALUES and data["status"] not in STATUS_VALUES[schema]:
        raise ValueError(f"status must be one of {sorted(STATUS_VALUES[schema])}")
    if schema in VERDICT_VALUES and data["verdict"] not in VERDICT_VALUES[schema]:
        raise ValueError(f"verdict must be one of {sorted(VERDICT_VALUES[schema])}")
    if schema == "review" and data["verdict"] == "block" and not data["blocking"]:
        raise ValueError("a 'block' verdict needs at least one Blocking Finding")
    if schema == "review" and data["verdict"] == "pass" and data["blocking"]:
        raise ValueError("a 'pass' verdict cannot carry Blocking Findings")
    return data


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("transcript")
    parser.add_argument("--schema", required=True, choices=sorted(REQUIRED))
    parser.add_argument("--out", required=True)
    args = parser.parse_args(argv)
    try:
        with open(args.transcript) as fh:
            data = parse(final_message(fh), args.schema)
    except (OSError, ValueError) as err:
        print(f"::error::{err}")
        return 1
    with open(args.out, "w") as fh:
        json.dump(data, fh, indent=2)
    return 0


if __name__ == "__main__":
    sys.exit(main())
