#!/bin/bash
# Saves a screenshot under the run's evidence name, and a copy scaled to device points for viewing.
#
# Usage: evidence.sh <udid> <flow id> <build: upgrade|main|upgrade-beta|main-beta> [<step>]
#   -> $RUN_DIR/evidence/<flow id>[-<step>]-<build>.png   full resolution, for the ticket (AGENT.md §6)
#   -> $RUN_DIR/view/<same name>                          scaled so 1 pixel = 1 point: Read this one
# Prints the view path, then the evidence file name to put in the run sheet.
#
# <step> is a short slug for flows with several screenshots: before, translated, pencil, find, ...
# The file is named after the branch (-upgrade, -main) for beta builds too, as AGENT.md §6 names it.
. "$(dirname "$0")/lib.sh"
load_run

[ $# -ge 3 ] || die "usage: evidence.sh <udid> <flow id> <$BUILDS_HELP> [<step>]"
udid="$1" flow="$2" build="$3" step="${4:-}"
[[ "$flow" =~ ^[a-z0-9][a-z0-9-]*(\.[a-z0-9][a-z0-9.-]*)+$ ]] || die "not a flow id: $flow"
app_for "$build" >/dev/null
build="${build%-beta}"
step=$(echo "$step" | tr '[:upper:] _' '[:lower:]--' | tr -cd 'a-z0-9-')

name="$flow${step:+-$step}-$build.png"
mkdir -p "$RUN_DIR/evidence" "$RUN_DIR/view"
xcrun simctl io "$udid" screenshot --type=png "$RUN_DIR/evidence/$name" >/dev/null 2>&1 || die "screenshot of $udid failed"
sips --resampleWidth "$POINTS_W" "$RUN_DIR/evidence/$name" --out "$RUN_DIR/view/$name" >/dev/null
echo "$RUN_DIR/view/$name"
echo "$name"
