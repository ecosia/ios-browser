#!/bin/bash
# Everything before the subagents: picks the flows, sets up simulator pairs, builds both apps,
# installs them, writes the run sheet and one brief per area.
#
# Usage: prepare.sh <release> [<area> | <flow id> ...] [--from-run <run file>]
#                   [--pairs N] [--locale de] [--device "iPhone 13 mini"]
#                   [--upgrade-ref origin/upgrade/firefox] [--main-ref origin/main]
#                   [--runner "agent: <model>"] [--keep-intermediates] [--no-fetch]
#
# Creates $ROOT/<release>/<date>-agent-<device>-<locale>[-n]/ (evidence, briefs, results, run.env),
# points $ROOT/current at it, and prints the pairs and the areas to hand out.
# Pairs default to the number of areas, at most 3 (six simulators on a 32 GB Mac).
. "$(dirname "$0")/lib.sh"

release="" selectors=() from_run="" pairs="" locale=de device="iPhone 13 mini"
upgrade_ref=origin/upgrade/firefox main_ref=origin/main runner="agent" build_flags=()
while [ $# -gt 0 ]; do
  case "$1" in
    --from-run) from_run="$2"; shift 2 ;;
    --pairs) pairs="$2"; shift 2 ;;
    --locale) locale="$2"; shift 2 ;;
    --device) device="$2"; shift 2 ;;
    --upgrade-ref) upgrade_ref="$2"; shift 2 ;;
    --main-ref) main_ref="$2"; shift 2 ;;
    --runner) runner="$2"; shift 2 ;;
    --keep-intermediates|--no-fetch) build_flags+=("$1"); shift ;;
    --*) die "unknown option $1" ;;
    *) if [ -z "$release" ]; then release="$1"; else selectors+=("$1"); fi; shift ;;
  esac
done
[ -n "$release" ] || die "usage: prepare.sh <release> [areas or flow ids] [options]"

repo=$(repo_root)
date=$(date +%Y-%m-%d)
slug="$date-agent-$(echo "$device" | tr '[:upper:]' '[:lower:]' | tr -d ' ()')-$locale"
run="$ROOT/$release/$slug" n=2
while [ -e "$run" ]; do run="$ROOT/$release/$slug-$n"; n=$((n + 1)); done
mkdir -p "$run"
log "run folder: $run"

# 1. Flows -> plan.json and one brief per area.
args=("$release")
[ ${#selectors[@]} -gt 0 ] && args+=("${selectors[@]}")
[ -n "$from_run" ] && args+=(--from-run "$from_run")
areas=$(python3 "$SCRIPTS/select_flows.py" "${args[@]}" --out "$run")
n_areas=$(echo "$areas" | wc -l | tr -d ' ')
[ -n "$pairs" ] || pairs=$(( n_areas < 3 ? n_areas : 3 ))

# 2. Simulators.
log "setting up $pairs simulator pair(s)"
pair_lines=$("$SCRIPTS/sims.sh" --pairs "$pairs" --locale "$locale" --device "$device")
first_sim=$(echo "$pair_lines" | head -1 | cut -f2)
runtime_name=$(xcrun simctl list devices | grep -B100 -F "($first_sim)" | grep -E '^-- iOS' | tail -1 | sed -E 's/-- (iOS [0-9.]+) --/\1/')

# 3. Builds.
log "building $upgrade_ref and $main_ref (logs in $BUILDS/logs)"
builds=$("$SCRIPTS/build.sh" upgrade="$upgrade_ref" main="$main_ref" --sim "$first_sim" "${build_flags[@]+"${build_flags[@]}"}")
up_line=$(echo "$builds" | grep '^upgrade')
mn_line=$(echo "$builds" | grep '^main')
up_app=$(echo "$up_line" | cut -f3) mn_app=$(echo "$mn_line" | cut -f3)

# 4. Run sheet.
python3 "$repo/firefox-ios/EcosiaUpgrade/tools/test_plan.py" --todo "$release" >"$run/sheet.md"

{
  q() { printf "%s=%q\n" "$1" "$2"; }
  q RELEASE "$release"; q RUN_DATE "$date"; q RUNNER "$runner"; q LOCALE "$locale"
  q DEVICE "$device"; q RUNTIME_NAME "$runtime_name"; q POINTS_W "$(points_width "$device")"
  q UPGRADE_REF "${upgrade_ref#origin/}"; q UPGRADE_SHA "$(echo "$up_line" | cut -f2)"; q UPGRADE_APP "$up_app"
  q UPGRADE_BUILT "$(cat "$(dirname "$up_app")/built")"
  q MAIN_REF "${main_ref#origin/}"; q MAIN_SHA "$(echo "$mn_line" | cut -f2)"; q MAIN_APP "$mn_app"
  q MAIN_BUILT "$(cat "$(dirname "$mn_app")/built")"
  q PAIRS "$pairs"
} >"$run/run.env"
echo "$pair_lines" >"$run/pairs.tsv"
ln -sfn "$run" "$ROOT/current"

# 5. Apps on every simulator, so "existing" flows have one; flows reinstall as their setup says.
pids=()
while IFS=$'\t' read -r _ up mn; do
  RUN_DIR="$run" "$SCRIPTS/fresh-install.sh" "$up" upgrade >/dev/null & pids+=($!)
  RUN_DIR="$run" "$SCRIPTS/fresh-install.sh" "$mn" main >/dev/null & pids+=($!)
done <<<"$pair_lines"
for pid in "${pids[@]}"; do wait "$pid" || die "installing an app failed (see above)"; done

echo "RUN_DIR=$run"
echo "upgrade: ${upgrade_ref#origin/} $(echo "$up_line" | cut -f2 | cut -c1-10) ($(echo "$up_line" | cut -f4))"
echo "main:    ${main_ref#origin/} $(echo "$mn_line" | cut -f2 | cut -c1-10) ($(echo "$mn_line" | cut -f4))"
echo "pairs (n, upgrade udid, main udid):"
echo "$pair_lines"
echo "areas (area, flows; brief in $run/briefs/<area>.md):"
echo "$areas"
