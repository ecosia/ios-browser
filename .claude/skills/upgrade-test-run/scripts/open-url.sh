#!/bin/bash
# Opens a URL in a new Ecosia tab through the app's scheme, never by typing it: on a German simulator
# the simulated keyboard turns "/" into "-" (AGENT.md §3).
#
# Usage: open-url.sh <udid> <url>
# Runs `simctl openurl <udid> "ecosia://open-url?url=<percent-encoded url>"`, then checks for the
# first-launch "In „Ecosia“ öffnen?" prompt and prints accept-open-prompt.sh's answer:
# "tap <x> <y>" (tap it) or "no prompt".
. "$(dirname "$0")/lib.sh"

[ $# -eq 2 ] || die "usage: open-url.sh <udid> <url>"
udid="$1" url="$2"
encoded=$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$url")
xcrun simctl openurl "$udid" "ecosia://open-url?url=$encoded"
"$SCRIPTS/accept-open-prompt.sh" "$udid" 3
