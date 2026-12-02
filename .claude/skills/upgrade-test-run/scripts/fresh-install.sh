#!/bin/bash
# Setup "fresh install" (AGENT.md §2): removes the app and its data, installs the build, launches it.
#
# Usage: fresh-install.sh <udid> <upgrade|main|upgrade-beta|main-beta> [launch arguments...]
# Uninstalling resets the app's data and the one-time "In „Ecosia“ öffnen?" prompt. The other scheme's
# app (Ecosia or Ecosia Beta) is uninstalled too: both register ecosia://, and open-url.sh must reach
# the build under test. Use `xcrun simctl erase` only when a flow needs a clean device, then run
# sims.sh again for the language.
. "$(dirname "$0")/lib.sh"
load_run

[ $# -ge 2 ] || die "usage: fresh-install.sh <udid> <$BUILDS_HELP> [launch arguments...]"
udid="$1" build="$2" app=$(app_for "$2"); shift 2
bundle=$(bundle_for "$build")
for b in "$bundle" "$(other_bundle_for "$build")"; do
  xcrun simctl terminate "$udid" "$b" 2>/dev/null || true
  xcrun simctl uninstall "$udid" "$b" 2>/dev/null || true
done
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" "$bundle" "$@" >/dev/null
echo "fresh install of the $(basename "$(dirname "$app")") build ($bundle) on $udid, launched"
