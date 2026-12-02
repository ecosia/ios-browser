#!/bin/bash
# Creates or reuses simulator pairs (one for the upgrade build, one for main) in the run's language,
# and boots them.
#
# Usage: sims.sh [--pairs N] [--locale de] [--device "iPhone 13 mini"] [--runtime <runtime id>]
# Prints one line per pair: <n> TAB <upgrade udid> TAB <main udid>
#
# Names: "<device> upgrade-test-run <locale> <n> upgrade|main". Reusing them matters: the iOS Simulator
# tool asks the user once per new simulator (AGENT.md §3).
# The language is set with AppleLanguages/AppleLocale and applies after a reboot (AGENT.md §2); a
# simulator that already has it isn't rebooted. The keyboard's first-use swipe-typing tip is marked as
# seen (it covers the keys and swallows taps), and auto-capitalisation and auto-correction are off, so
# typed text arrives as typed. Simulators are set up in parallel.
. "$(dirname "$0")/lib.sh"

pairs=1 locale=de device="iPhone 13 mini" runtime=""
while [ $# -gt 0 ]; do
  case "$1" in
    --pairs) pairs="$2"; shift 2 ;;
    --locale) locale="$2"; shift 2 ;;
    --device) device="$2"; shift 2 ;;
    --runtime) runtime="$2"; shift 2 ;;
    *) die "unknown argument $1" ;;
  esac
done

case "$locale" in
  *-*) lang="$locale" ;;
  de) lang=de-DE ;; en) lang=en-US ;; fr) lang=fr-FR ;; it) lang=it-IT ;; es) lang=es-ES ;; nl) lang=nl-NL ;;
  *) lang="$locale-$(echo "$locale" | tr '[:lower:]' '[:upper:]')" ;;
esac
apple_locale="${lang/-/_}"

if [ -z "$runtime" ]; then
  # The identifier alone: some Xcode versions print a status after it (perform_snapshot_tests.sh does the same).
  runtime=$(xcrun simctl list runtimes available | grep -oE 'com\.apple\.CoreSimulator\.SimRuntime\.iOS-[0-9-]+' | sort -t- -k2,2n -k3,3n | tail -1)
  [ -n "$runtime" ] || die "no iOS simulator runtime installed"
fi
devtype=$(xcrun simctl list devicetypes | sed -nE "s/^$device \((com\.apple\.CoreSimulator\.SimDeviceType\.[^)]+)\)$/\1/p" | head -1)
[ -n "$devtype" ] || die "unknown device type '$device'"

find_sim() { xcrun simctl list devices available | grep -F "    $1 (" | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/' | head -1; }

ensure_sim() { # name -> udid, booted, in the run's language
  local name="$1" udid current
  udid=$(find_sim "$name")
  if [ -z "$udid" ]; then
    udid=$(xcrun simctl create "$name" "$devtype" "$runtime")
    log "created $name ($udid)"
  fi
  [ "$(sim_state "$udid")" = "Booted" ] || xcrun simctl boot "$udid" 2>/dev/null || true
  wait_booted "$udid"
  # Every setting this script writes, so a simulator that drifted on any of them is set up again.
  pref() { xcrun simctl spawn "$udid" defaults read "$@" 2>/dev/null || echo unset; }
  current="$(pref -g AppleLanguages | tr -d ' \n"()' | cut -d, -f1) $(pref -g AppleLocale)"
  for key in DidShowContinuousPathIntroduction KeyboardAutocapitalization KeyboardAutocorrection; do
    current="$current $(pref com.apple.Preferences "$key")"
  done
  if [ "$current" != "$lang $apple_locale 1 0 0" ]; then
    xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array "$lang"
    xcrun simctl spawn "$udid" defaults write -g AppleLocale -string "$apple_locale"
    xcrun simctl spawn "$udid" defaults write com.apple.Preferences DidShowContinuousPathIntroduction -bool true
    xcrun simctl spawn "$udid" defaults write com.apple.Preferences KeyboardAutocapitalization -bool false
    xcrun simctl spawn "$udid" defaults write com.apple.Preferences KeyboardAutocorrection -bool false
    xcrun simctl shutdown "$udid"
    xcrun simctl boot "$udid"
    wait_booted "$udid"
    log "$name: language $lang, keyboard set up (rebooted)"
  fi
  echo "$udid"
}

# Create sequentially (simctl create isn't safe to race), then boot and configure in parallel.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for n in $(seq 1 "$pairs"); do
  for b in upgrade main; do
    name="$device upgrade-test-run $locale $n $b"
    [ -n "$(find_sim "$name")" ] || { xcrun simctl create "$name" "$devtype" "$runtime" >/dev/null; log "created $name"; }
    ( ensure_sim "$name" >"$tmp/$n-$b" ) &
  done
done
wait
for n in $(seq 1 "$pairs"); do
  [ -s "$tmp/$n-upgrade" ] && [ -s "$tmp/$n-main" ] || die "pair $n couldn't be set up"
  printf '%s\t%s\t%s\n' "$n" "$(cat "$tmp/$n-upgrade")" "$(cat "$tmp/$n-main")"
done
