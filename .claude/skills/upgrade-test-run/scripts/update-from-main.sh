#!/bin/bash
# Setup "update from main" (AGENT.md §2), in two steps around the flow's own state:
#
#   update-from-main.sh <udid> main      fresh install of the main build, launched: now create the state
#   update-from-main.sh <udid> upgrade   the upgrade build installed over it and launched
#
# The same with main-beta, then upgrade-beta, for flows signed in to a test account (scheme EcosiaBeta).
# The second step keeps the data container, as an App Store update does. Run both on the pair's
# upgrade simulator; the main simulator can do the same steps without the second one to compare.
. "$(dirname "$0")/lib.sh"
load_run

[ $# -eq 2 ] || die "usage: update-from-main.sh <udid> main|upgrade|main-beta|upgrade-beta"
udid="$1"
case "$2" in
  main|main-beta)
    "$SCRIPTS/fresh-install.sh" "$udid" "$2" >/dev/null
    echo "$2 installed fresh on $udid and launched: create the flow's state, then run: update-from-main.sh $udid ${2/main/upgrade}" ;;
  upgrade|upgrade-beta)
    app=$(app_for "$2") bundle=$(bundle_for "$2")
    xcrun simctl get_app_container "$udid" "$bundle" data >/dev/null 2>&1 \
      || die "$bundle isn't installed on $udid: run update-from-main.sh $udid ${2/upgrade/main} first"
    xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
    xcrun simctl install "$udid" "$app"
    xcrun simctl launch "$udid" "$bundle" >/dev/null
    echo "$2 installed over ${2/upgrade/main} on $udid (data kept) and launched" ;;
  *) die "second argument must be main, upgrade, main-beta or upgrade-beta" ;;
esac
