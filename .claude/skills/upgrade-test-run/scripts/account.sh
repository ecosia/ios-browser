#!/bin/bash
# Copies a test account's username (email) or password to a simulator's pasteboard (AGENT.md §5).
# The value goes from the password store straight into `simctl pbcopy`: it is never printed, so it never
# reaches the agent's transcript. Paste it in the field: long-press it, then "Einsetzen".
#
# Usage: account.sh <udid> "<account>" username|password   copy that field to the simulator's pasteboard
#        account.sh <udid> clear                           empty the simulator's pasteboard (after sign-in)
#        account.sh --check ["<account>"]                  can the account be read? ("ok: ..." or "blocked: ...")
#
# <account> is the name in a flow's Setup line: signed in as "iOS QA staging 1". Stores, per account:
#
# - macOS Keychain (default): a generic password, service "ecosia-upgrade-test-run: <account>", account
#   attribute the email, password the password. The user adds it once (it prompts for the password):
#     security add-generic-password -s "ecosia-upgrade-test-run: iOS QA staging 1" -a "<email>" -w
# - Bitwarden: a line "<account> TAB bitwarden:<item id or name>" in $ROOT/accounts.tsv (outside git),
#   the Bitwarden CLI (bw) logged in, and the vault unlocked for scripts:
#     bw unlock --raw > ~/EcosiaUpgradeRuns/bw-session && chmod 600 ~/EcosiaUpgradeRuns/bw-session
#   (or BW_SESSION in the environment). `bw lock` ends that session.
#
# The repository never holds emails, passwords, item ids or session keys.
#
# The copy is checked inside this script (the simulator's pasteboard must equal the value) and is
# "blocked" when it doesn't land. On 2026-12-02 (Xcode 27.2, iOS 26.5) it didn't: `simctl pbcopy` left
# the pasteboard as it was, and every booted simulator mirrored the Mac's clipboard instead, even with
# Simulator's PasteboardAutomaticSync off and after a reboot. `simctl pbpaste` then shows the user's own
# clipboard: never print it.
#
# Exit 3 and a line "blocked: <reason>" when the account can't be read, the copy or the clearing doesn't
# land, or a field is empty: record the flow as blocked with that reason. Don't work around it (no typing
# a password from elsewhere); the user fixes the store. Messages name the account and the store's kind
# (Keychain, Bitwarden), never a Bitwarden item id or name: they end up in transcripts and run files.
. "$(dirname "$0")/lib.sh"

ACCOUNTS="$ROOT/accounts.tsv"
BW_SESSION_FILE="$ROOT/bw-session"
SERVICE_PREFIX="ecosia-upgrade-test-run: "
blocked() { echo "blocked: $*"; exit 3; }

store_for() { # account -> keychain | bitwarden:<item>
  local line
  line=$(awk -F'\t' -v a="$1" '$1 == a { print $2; exit }' "$ACCOUNTS" 2>/dev/null || true)
  echo "${line:-keychain}"
}

store_kind() { # account -> Keychain | Bitwarden | an unknown store
  case "$(store_for "$1")" in keychain) echo Keychain ;; bitwarden:*) echo Bitwarden ;; *) echo "an unknown store" ;; esac
}

bw_ready() {
  command -v bw >/dev/null 2>&1 || blocked "the Bitwarden CLI (bw) isn't installed (brew install bitwarden-cli, then bw login)"
  if [ -z "${BW_SESSION:-}" ] && [ -s "$BW_SESSION_FILE" ]; then
    BW_SESSION=$(cat "$BW_SESSION_FILE"); export BW_SESSION
  fi
  bw status 2>/dev/null | grep -q '"status":"unlocked"' \
    || blocked "the Bitwarden vault is locked for scripts (the user runs: bw unlock --raw > $BW_SESSION_FILE)"
}

# Exits with "blocked: <reason>" unless the account's store can give its fields. Prints nothing else.
check_account() { # account
  local store
  store=$(store_for "$1")
  case "$store" in
    keychain)
      security find-generic-password -s "$SERVICE_PREFIX$1" >/dev/null 2>&1 \
        || blocked "no Keychain item \"$SERVICE_PREFIX$1\" (the user adds it: security add-generic-password -s \"$SERVICE_PREFIX$1\" -a <email> -w)" ;;
    bitwarden:*)
      bw_ready
      bw get --nointeraction item "${store#bitwarden:}" >/dev/null 2>&1 \
        || blocked "Bitwarden has no single item for \"$1\" (put the item id in its line of $ACCOUNTS)" ;;
    *) blocked "the line of \"$1\" in $ACCOUNTS names an unknown store (keychain or bitwarden:<item>)" ;;
  esac
}

# Writes the field to stdout, for a pipe into pbcopy only. Call check_account first.
read_field() { # account field
  local store
  store=$(store_for "$1")
  case "$store" in
    keychain)
      if [ "$2" = password ]; then
        security find-generic-password -s "$SERVICE_PREFIX$1" -w | tr -d '\n'
      else
        security find-generic-password -s "$SERVICE_PREFIX$1" | sed -nE 's/^ *"acct"<blob>="(.*)"$/\1/p' | tr -d '\n'
      fi ;;
    bitwarden:*)
      bw get --nointeraction "$2" "${store#bitwarden:}" ;;
  esac
}

# Copies stdin to the simulator's pasteboard and checks it arrived, without printing either.
to_sim() { # udid
  local value
  value=$(cat)
  printf '%s' "$value" | xcrun simctl pbcopy "$1" 2>/dev/null \
    || blocked "simctl pbcopy failed for $1 (is the simulator booted?)"
  [ "$(xcrun simctl pbpaste "$1" 2>/dev/null)" = "$value" ] \
    || blocked "simctl pbcopy didn't reach the simulator's pasteboard (it mirrors the Mac's clipboard instead; see account.sh)"
}

case "${1:-}" in
  --check)
    if [ -n "${2:-}" ]; then
      check_account "$2"
      echo "ok: \"$2\" is readable from $(store_kind "$2")"
    else
      echo "ok: no account given; stores: Keychain (default), Bitwarden per $ACCOUNTS"
    fi ;;
  "")
    die "usage: account.sh <udid> \"<account>\" username|password | account.sh <udid> clear | account.sh --check [\"<account>\"]" ;;
  *)
    udid="$1"
    if [ "${2:-}" = clear ]; then
      printf '' | xcrun simctl pbcopy "$udid" 2>/dev/null \
        || blocked "simctl pbcopy failed for $udid (is the simulator booted?)"
      # Checked without printing it: the pasteboard may still hold a credential, or the Mac's clipboard.
      [ -z "$(xcrun simctl pbpaste "$udid" 2>/dev/null)" ] \
        || blocked "the pasteboard of $udid isn't empty after simctl pbcopy (see account.sh); the user clears it"
      echo "emptied the pasteboard of $udid"; exit 0
    fi
    [ $# -eq 3 ] && { [ "$3" = username ] || [ "$3" = password ]; } \
      || die "usage: account.sh <udid> \"<account>\" username|password"
    check_account "$2"
    [ "$(store_for "$2")" = keychain ] || bw_ready  # exports BW_SESSION for read_field
    value=$(read_field "$2" "$3") || blocked "couldn't read the $3 of \"$2\" from $(store_kind "$2")"
    [ -n "$value" ] || blocked "the $3 of \"$2\" is empty in $(store_kind "$2")"
    printf '%s' "$value" | to_sim "$udid"
    unset value
    echo "copied the $3 of \"$2\" to the pasteboard of $udid: long-press the field, then Einsetzen" ;;
esac
