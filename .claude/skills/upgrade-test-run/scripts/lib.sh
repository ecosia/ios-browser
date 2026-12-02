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
BUNDLE_ID="com.ecosia.ecosiaapp"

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

# App path for a build name: upgrade | main.
app_for() {
  case "$1" in
    upgrade) echo "$UPGRADE_APP" ;;
    main) echo "$MAIN_APP" ;;
    *) die "build must be upgrade or main, not '$1'" ;;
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
