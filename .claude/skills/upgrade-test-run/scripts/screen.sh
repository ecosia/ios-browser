#!/bin/bash
# Reads a simulator's screen as text, with tap targets, without sending an image to the agent.
#
# Usage: screen.sh <udid>                 every text block: <x> TAB <y> TAB <w> TAB <h> TAB <text>
#        screen.sh <udid> --find <text>   "<x> <y>" of the first block containing <text> (case-insensitive);
#                                         exit 1 if none
#        screen.sh <udid> --wait <text> [seconds]   like --find, polling until it appears (default 10 s)
#
# Coordinates are device points: pass them straight to the simulator tool's tap. Text recognition
# (Vision, de-DE + en-US) reads labels, not icons: judge icons, colours and layout from a screenshot
# (evidence.sh). OCR can split or merge words; search for a distinctive part of a label.
. "$(dirname "$0")/lib.sh"

[ $# -ge 1 ] || die "usage: screen.sh <udid> [--find <text> | --wait <text> [seconds]]"
udid="$1"; shift

ocr="$ROOT/bin/ocr"
src="$SCRIPTS/ocr.swift"
if [ ! -x "$ocr" ] || [ "$src" -nt "$ocr" ]; then
  mkdir -p "$ROOT/bin"
  # Atomic: parallel subagents may build it at the same time.
  xcrun swiftc -O "$src" -o "$ocr.$$" >&2 && mv -f "$ocr.$$" "$ocr" || die "could not build $ocr"
fi

name=$(xcrun simctl list devices | grep -F "($udid)" | sed -E 's/^ +(.*) \([0-9A-F-]{36}\).*/\1/' | head -1)
[ -n "$name" ] || die "no simulator $udid"
width=390
for t in "iPhone 13 mini" "iPhone 12 mini" "iPhone 17 Pro Max" "iPhone 16 Pro Max" "iPhone 17 Pro" "iPhone 16 Pro" "iPhone 17"; do
  case "$name" in "$t"*) width=$(points_width "$t"); break ;; esac
done

tmp=$(mktemp -t screen).png
trap 'rm -f "$tmp"' EXIT
read_screen() { xcrun simctl io "$udid" screenshot --type=png "$tmp" >/dev/null 2>&1 && "$ocr" "$tmp" "$width"; }

find_text() { # text -> "x y" of the first match
  read_screen | awk -F'\t' -v q="$1" 'index(tolower($5), tolower(q)) { print $1, $2; found=1; exit } END { exit !found }'
}

case "${1:-}" in
  "") read_screen ;;
  --find) find_text "$2" ;;
  --wait)
    deadline=$(( $(date +%s) + ${3:-10} ))
    until find_text "$2"; do
      [ "$(date +%s)" -lt "$deadline" ] || exit 1
      sleep 1
    done ;;
  *) die "unknown argument $1" ;;
esac
