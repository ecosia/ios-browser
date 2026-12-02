#!/bin/bash
# Finds iOS's "In „Ecosia“ öffnen?" prompt, which the first ecosia:// URL after an install shows
# (AGENT.md §3), and prints where to tap "Öffnen".
#
# Usage: accept-open-prompt.sh <udid> [seconds to wait, default 4]
# Prints "tap <x> <y>" (then tap it with the simulator tool) or "no prompt".
# A shell can't tap; this saves the screenshot needed to find the button.
. "$(dirname "$0")/lib.sh"

udid="$1" wait="${2:-4}"
if "$SCRIPTS/screen.sh" "$udid" --wait "öffnen?" "$wait" >/dev/null 2>&1 \
   || "$SCRIPTS/screen.sh" "$udid" --find "Open in" >/dev/null 2>&1; then
  # The button is the last "Öffnen"/"Open" block (the title contains the word too).
  "$SCRIPTS/screen.sh" "$udid" | awk -F'\t' '$5 == "Öffnen" || $5 == "Open" { x=$1; y=$2 } END { if (x) print "tap", x, y; else exit 1 }' \
    || echo "prompt found, button not read: take a screenshot"
else
  echo "no prompt"
fi
