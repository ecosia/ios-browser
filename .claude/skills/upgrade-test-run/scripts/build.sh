#!/bin/bash
# Builds Client.app (scheme Ecosia, Debug, simulator) for each <label>=<ref>, one after the other.
#
# Usage: build.sh upgrade=origin/upgrade/firefox main=origin/main --sim <udid> [--keep-intermediates] [--no-fetch]
# Prints one line per build: <label> TAB <commit> TAB <path to Client.app> TAB built|reused
#
# - Each label has its own detached worktree ($ROOT/builds/checkouts/<label>) and DerivedData
#   ($ROOT/builds/dd/<label>), reused from run to run; the main repository's checkout is never touched.
# - An app already built from a commit with the same app code (only docs, tests, the test plan or CI
#   differ) is reused instead of rebuilt.
# - The user scripts (webpack bundles such as MainFrameAtDocumentEnd.js) are git-ignored, so a fresh
#   worktree has none and tuist-setup.sh --skip-bootstrap doesn't build them: `npm ci` (when the lockfile
#   changed) and `npm run build` run before the project is generated (Tuist only lists bundles that
#   exist then), and an app without every bundle is rejected.
#   Without them translations, find in page, reader mode and autofill silently don't work (2026-12-02).
# - After copying Client.app to $ROOT/builds/apps/<label>-<commit>/, the build intermediates and
#   products are deleted: two full builds filled the disk on 2026-11-30 (733 MB left). Pass
#   --keep-intermediates to keep them for a faster incremental build next time.
. "$(dirname "$0")/lib.sh"

specs=() sim="" keep=0 fetch=1
while [ $# -gt 0 ]; do
  case "$1" in
    --sim) sim="$2"; shift 2 ;;
    --keep-intermediates) keep=1; shift ;;
    --no-fetch) fetch=0; shift ;;
    *=*) specs+=("$1"); shift ;;
    *) die "unknown argument $1" ;;
  esac
done
[ ${#specs[@]} -gt 0 ] || die "nothing to build: pass <label>=<ref>"
[ -n "$sim" ] || die "--sim <udid> is required (the build destination)"

repo=$(repo_root)
mkdir -p "$BUILDS/apps" "$BUILDS/checkouts" "$BUILDS/dd" "$BUILDS/logs"
[ $fetch = 1 ] && git -C "$repo" fetch -q origin

# Paths that don't change the app: a commit that differs from a built one only here reuses its app.
NOT_APP=(':(exclude)firefox-ios/EcosiaUpgrade' ':(exclude).claude' ':(exclude).github' ':(exclude)*.md'
         ':(exclude)firefox-ios/EcosiaTests' ':(exclude)firefox-ios/firefox-ios-tests'
         ':(exclude)firefox-ios/Ecosia/Ecosia.docc')

# The webpack bundles every app must contain: every `entry` of webpack.config.js, the same on main and
# upgrade/firefox on 2026-12-02. Some are also in git; the check is for the bundle, not who made it.
USER_SCRIPTS=(AllFramesAtDocumentStart AllFramesAtDocumentEnd MainFrameAtDocumentStart MainFrameAtDocumentEnd
              WebcompatAllFramesAtDocumentStart NightModeAllFramesAtDocumentStart AutofillAllFramesAtDocumentStart
              AddressFormManager TranslationsEngine translations-engine.worker)
missing_scripts() { # app -> names of missing bundles
  local s
  for s in "${USER_SCRIPTS[@]}"; do [ -f "$1/$s.js" ] || echo "$s.js"; done
}

reusable() { # label sha -> path of an app built from equivalent code, or nothing
  local d
  for d in $(ls -dt "$BUILDS/apps/$1"-* 2>/dev/null); do
    [ -d "$d/Client.app" ] && [ -f "$d/commit" ] || continue
    [ -z "$(missing_scripts "$d/Client.app")" ] || continue
    if git -C "$repo" diff --quiet "$(cat "$d/commit")" "$2" -- . "${NOT_APP[@]}" 2>/dev/null; then
      echo "$d/Client.app"; return
    fi
  done
}

build_one() { # label ref
  local label="$1" ref="$2" sha short co dd out app gen bl
  sha=$(git -C "$repo" rev-parse --verify "$ref^{commit}") || die "unknown ref $ref"
  short=${sha:0:10}
  app=$(reusable "$label" "$sha")
  if [ -n "$app" ]; then
    printf '%s\t%s\t%s\treused\n' "$label" "$sha" "$app"; return
  fi

  co="$BUILDS/checkouts/$label" dd="$BUILDS/dd/$label"
  gen="$BUILDS/logs/$label-generate.log" bl="$BUILDS/logs/$label-build.log"
  if [ -e "$co/.git" ]; then
    git -C "$co" checkout -q -f --detach "$sha" >&2
  else
    git -C "$repo" worktree prune
    git -C "$repo" worktree add -q --detach "$co" "$sha" >&2
  fi
  log "$label: building the user scripts (webpack)"
  ( cd "$co" && {
      if ! cmp -s package-lock.json node_modules/.upgrade-test-run-lock 2>/dev/null; then
        npm ci --no-audit --no-fund >"$gen.npm" 2>&1 && cp package-lock.json node_modules/.upgrade-test-run-lock
      fi
      npm run build >>"$gen.npm" 2>&1
    } ) || { tail -20 "$gen.npm" >&2; die "$label: npm ci / npm run build failed (if npm got a 403, see the aikido-device-protection skill)"; }
  log "$label: generating the project (after the user scripts: Tuist lists the bundles that exist) at $short ($gen)"
  ( cd "$co" && { ./tuist-setup.sh --no-open --skip-bootstrap >"$gen" 2>&1 || ./tuist-setup.sh --no-open >>"$gen" 2>&1; } ) \
    || { tail -20 "$gen" >&2; die "$label: project generation failed"; }
  log "$label: building ($bl)"
  ( cd "$co" && xcodebuild -scheme Ecosia -project firefox-ios/Client.xcodeproj -configuration Debug \
      -destination "id=$sim" -clonedSourcePackagesDirPath firefox-ios/SourcePackages \
      -derivedDataPath "$dd" -skipMacroValidation -skipPackagePluginValidation build >"$bl" 2>&1 ) \
    || { grep -E "error:|BUILD FAILED" "$bl" | tail -20 >&2; die "$label: build failed"; }

  local missing
  missing=$(missing_scripts "$dd/Build/Products/Debug-iphonesimulator/Client.app")
  [ -z "$missing" ] || die "$label: the app lacks user scripts: $(echo $missing)"
  out="$BUILDS/apps/$label-$short"
  rm -rf "$out"; mkdir -p "$out"
  cp -R "$dd/Build/Products/Debug-iphonesimulator/Client.app" "$out/"
  echo "$sha" >"$out/commit"
  date +%Y-%m-%d >"$out/built"
  if [ $keep = 0 ]; then
    rm -rf "$dd/Build/Intermediates.noindex" "$dd/Build/Products" "$dd/Index.noindex" "$dd/Logs"
  fi
  # Keep the two newest apps per label.
  ls -dt "$BUILDS/apps/$label"-* 2>/dev/null | tail -n +3 | while read -r old; do rm -rf "$old"; done
  log "$label: built $short; $(df -h / | awk 'NR==2 {print $4}') free"
  printf '%s\t%s\t%s\tbuilt\n' "$label" "$sha" "$out/Client.app"
}

for spec in "${specs[@]}"; do
  build_one "${spec%%=*}" "${spec#*=}"
done
