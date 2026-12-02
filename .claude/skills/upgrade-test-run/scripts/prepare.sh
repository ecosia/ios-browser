#!/bin/bash
# Everything before the subagents: picks the flows, sets up simulator pairs, builds both apps,
# installs them, writes the run sheet and one brief per area. When flows signed in to a test account
# are selected (the "signed-in" brief), it also builds both branches' EcosiaBeta apps (staging).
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
beta=0
echo "$areas" | cut -f3 | grep -qx beta && beta=1
[ -n "$pairs" ] || pairs=$(( n_areas < 3 ? n_areas : 3 ))

# 2. Simulators.
log "setting up $pairs simulator pair(s)"
pair_lines=$("$SCRIPTS/sims.sh" --pairs "$pairs" --locale "$locale" --device "$device")
first_sim=$(echo "$pair_lines" | head -1 | cut -f2)
runtime_name=$(xcrun simctl list devices | grep -B100 -F "($first_sim)" | grep -E '^-- iOS' | tail -1 | sed -E 's/-- (iOS [0-9.]+) --/\1/')

# 3. Builds: scheme Ecosia always (every pair gets it installed), EcosiaBeta for the signed-in brief.
specs=(upgrade="$upgrade_ref" main="$main_ref")
[ $beta = 1 ] && specs+=(upgrade-beta="$upgrade_ref" main-beta="$main_ref")
log "building $upgrade_ref and $main_ref$([ $beta = 1 ] && echo ", Ecosia and EcosiaBeta") (logs in $BUILDS/logs)"
builds=$("$SCRIPTS/build.sh" "${specs[@]}" --sim "$first_sim" "${build_flags[@]+"${build_flags[@]}"}")
line_of() { echo "$builds" | awk -F'\t' -v l="$1" '$1 == l'; }
up_line=$(line_of upgrade) mn_line=$(line_of main)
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
  q BUNDLE_ID "$BUNDLE_ID"
  if [ $beta = 1 ]; then
    upb_line=$(line_of upgrade-beta) mnb_line=$(line_of main-beta)
    q BETA_BUNDLE_ID "$BETA_BUNDLE_ID"
    q UPGRADE_BETA_SHA "$(echo "$upb_line" | cut -f2)"; q UPGRADE_BETA_APP "$(echo "$upb_line" | cut -f3)"
    q UPGRADE_BETA_BUILT "$(cat "$(dirname "$(echo "$upb_line" | cut -f3)")/built")"
    q MAIN_BETA_SHA "$(echo "$mnb_line" | cut -f2)"; q MAIN_BETA_APP "$(echo "$mnb_line" | cut -f3)"
    q MAIN_BETA_BUILT "$(cat "$(dirname "$(echo "$mnb_line" | cut -f3)")/built")"
  fi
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
if [ $beta = 1 ]; then
  echo "upgrade-beta: $(echo "$upb_line" | cut -f2 | cut -c1-10) ($(echo "$upb_line" | cut -f4)), main-beta: $(echo "$mnb_line" | cut -f2 | cut -c1-10) ($(echo "$mnb_line" | cut -f4)); the signed-in brief installs them itself"
  # Each account of the selected flows, so a missing store shows now, not once a subagent has started.
  while IFS= read -r account; do
    "$SCRIPTS/account.sh" --check "$account" >&2 \
      || log "the flows signed in as \"$account\" will be blocked until that's fixed (AGENT.md §5)"
  done < <(python3 -c 'import json, sys; print("\n".join(json.load(open(sys.argv[1]))["accounts"]))' "$run/plan.json")
fi
echo "pairs (n, upgrade udid, main udid):"
echo "$pair_lines"
echo "areas (area, flows, scheme; brief in $run/briefs/<area>.md):"
echo "$areas"
