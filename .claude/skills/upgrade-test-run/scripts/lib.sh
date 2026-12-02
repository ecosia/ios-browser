# Shared settings for the upgrade-test-run scripts. Source it, don't run it.
#
# UPGRADE_TEST_RUN_ROOT  where builds, simulators' state and evidence live (outside git).
#                        Default: ~/EcosiaUpgradeRuns
# RUN_DIR                one run's folder (evidence, results, run.env). Default: $ROOT/current,
#                        a symlink prepare.sh points at the newest run.

set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPTS="$SKILL_DIR/scripts"
ROOT="${UPGRADE_TEST_RUN_ROOT:-$HOME/EcosiaUpgradeRuns}"
BUILDS="$ROOT/builds"
# Scheme Ecosia (production) and scheme EcosiaBeta (staging, for flows signed in to a test account).
# Both register the ecosia:// URL scheme, so a simulator has only one of them installed at a time.
BUNDLE_ID="com.ecosia.ecosiaapp"
BETA_BUNDLE_ID="com.ecosia.ecosiaapp.firefox"

die() { echo "error: $*" >&2; exit 2; }
log() { echo "[$(date +%H:%M:%S)] $*" >&2; }

# The repository the skill lives in (a worktree is fine).
repo_root() { git -C "$SKILL_DIR" rev-parse --show-toplevel; }

# Loads $RUN_DIR/run.env (written by prepare.sh): UPGRADE_APP, MAIN_APP, RELEASE, LOCALE, ...
load_run() {
  RUN_DIR="${RUN_DIR:-$ROOT/current}"
  [ -f "$RUN_DIR/run.env" ] || die "no run at $RUN_DIR (run prepare.sh first, or set RUN_DIR)"
  RUN_DIR="$(cd "$RUN_DIR" && pwd -P)"
  # shellcheck disable=SC1091
  . "$RUN_DIR/run.env"
}

# Build names: upgrade | main (scheme Ecosia), upgrade-beta | main-beta (scheme EcosiaBeta).
BUILDS_HELP="upgrade|main|upgrade-beta|main-beta"

# App path for a build name.
app_for() {
  local app
  case "$1" in
    upgrade) app="$UPGRADE_APP" ;;
    main) app="$MAIN_APP" ;;
    upgrade-beta) app="${UPGRADE_BETA_APP:-}" ;;
    main-beta) app="${MAIN_BETA_APP:-}" ;;
    *) die "build must be one of $BUILDS_HELP, not '$1'" ;;
  esac
  [ -n "$app" ] || die "this run has no $1 build (prepare.sh builds the beta apps only for flows signed in to a test account)"
  echo "$app"
}

# Bundle id for a build name.
bundle_for() {
  case "$1" in
    *-beta) echo "${BETA_BUNDLE_ID}" ;;
    *) echo "$BUNDLE_ID" ;;
  esac
}

# The other scheme's bundle id: uninstalled before an install, so ecosia:// URLs reach the right app.
other_bundle_for() {
  case "$1" in
    *-beta) echo "$BUNDLE_ID" ;;
    *) echo "${BETA_BUNDLE_ID}" ;;
  esac
}

# Points width of a device type, so a screenshot scaled to it has pixel = point.
points_width() {
  case "$1" in
    "iPhone 13 mini"|"iPhone 12 mini"|"iPhone SE (3rd generation)") echo 375 ;;
    "iPhone 17 Pro Max"|"iPhone 16 Pro Max") echo 440 ;;
    "iPhone 17 Pro"|"iPhone 16 Pro"|"iPhone 17") echo 402 ;;
    *) echo 390 ;;
  esac
}

# Booted-or-not state of a simulator.
sim_state() { xcrun simctl list devices | grep -F "($1)" | sed -E 's/.*\((Booted|Shutdown|Shutting Down|Booting)\).*/\1/' | head -1; }

wait_booted() { xcrun simctl bootstatus "$1" -b >/dev/null 2>&1 || true; }
