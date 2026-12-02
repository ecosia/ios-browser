#!/bin/bash
# A throwaway look at a simulator's screen: a screenshot scaled to device points (1 pixel = 1 point),
# a quarter of the full screenshot's size, so its coordinates go straight into a tap.
#
# Usage: peek.sh <udid> [seconds to wait first]
# Prints the image path; Read it. For screenshots the run sheet cites, use evidence.sh instead.
. "$(dirname "$0")/lib.sh"
load_run

udid="$1"
[ -n "${2:-}" ] && sleep "$2"
mkdir -p "$RUN_DIR/view"
out="$RUN_DIR/view/peek-$udid.png"
xcrun simctl io "$udid" screenshot --type=png "$out.full.png" >/dev/null 2>&1 || die "screenshot of $udid failed"
sips --resampleWidth "$POINTS_W" "$out.full.png" --out "$out" >/dev/null
rm -f "$out.full.png"
echo "$out"
