#!/bin/bash
# Setup "fresh install" (AGENT.md §2): removes the app and its data, installs the build, launches it.
#
# Usage: fresh-install.sh <udid> <upgrade|main> [launch arguments...]
# Uninstalling resets the app's data and the one-time "In „Ecosia“ öffnen?" prompt. Use
# `xcrun simctl erase` only when a flow needs a clean device, then run sims.sh again for the language.
. "$(dirname "$0")/lib.sh"
load_run

[ $# -ge 2 ] || die "usage: fresh-install.sh <udid> <upgrade|main> [launch arguments...]"
udid="$1" app=$(app_for "$2"); shift 2
xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl uninstall "$udid" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" "$BUNDLE_ID" "$@" >/dev/null
echo "fresh install of the $(basename "$(dirname "$app")") build on $udid, launched"
