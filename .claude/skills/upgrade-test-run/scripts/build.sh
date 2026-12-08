#!/bin/bash
# Builds Client.app for the simulator for each <label>=<ref>, one after the other.
#
# Usage: build.sh upgrade=origin/upgrade/firefox main=origin/main [upgrade-beta=... main-beta=...]
#                 --sim <udid> [--keep-intermediates] [--no-fetch]
# Prints one line per build: <label> TAB <commit> TAB <path to Client.app> TAB built|reused
#
# - A label ending in -beta builds scheme EcosiaBeta, configuration BetaDebug (bundle
#   com.ecosia.ecosiaapp.firefox, staging: the test accounts exist there only). Other labels build
#   scheme Ecosia, configuration Debug (com.ecosia.ecosiaapp, production).
# - Each label has its own apps ($ROOT/builds/apps/<label>-<commit>). A -beta label shares the detached
#   worktree ($ROOT/builds/checkouts/<label without -beta>) and DerivedData ($ROOT/builds/dd/...) of its
#   production label, reused from run to run; the main repository's checkout is never touched.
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
scheme_for() { case "$1" in *-beta) echo "EcosiaBeta BetaDebug" ;; *) echo "Ecosia Debug" ;; esac; }

# A label's app folders, newest first. Exactly <label>-<10 hex>: "upgrade-*" would match upgrade-beta's.
app_dirs() { ls -dt "$BUILDS/apps/$1"-?????????? 2>/dev/null || true; }

missing_scripts() { # app -> names of missing bundles
  local s
  for s in "${USER_SCRIPTS[@]}"; do [ -f "$1/$s.js" ] || echo "$s.js"; done
}

reusable() { # label sha -> path of an app built from equivalent code, or nothing
  local d
  for d in $(app_dirs "$1"); do
    [ -d "$d/Client.app" ] && [ -f "$d/commit" ] || continue
    [ -z "$(missing_scripts "$d/Client.app")" ] || continue
    if git -C "$repo" diff --quiet "$(cat "$d/commit")" "$2" -- . "${NOT_APP[@]}" 2>/dev/null; then
      echo "$d/Client.app"; return
    fi
  done
}

generate() { # label checkout log short: the user scripts, then the project
  local label="$1" co="$2" gen="$3" short="$4"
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
}

build_one() { # label ref
  local label="$1" ref="$2" sha short co dd out app gen bl scheme config products
  read -r scheme config <<<"$(scheme_for "$label")"
  sha=$(git -C "$repo" rev-parse --verify "$ref^{commit}") || die "unknown ref $ref"
  short=${sha:0:10}
  app=$(reusable "$label" "$sha")
  if [ -n "$app" ]; then
    printf '%s\t%s\t%s\treused\n' "$label" "$sha" "$app"; return
  fi

  co="$BUILDS/checkouts/${label%-beta}" dd="$BUILDS/dd/${label%-beta}"
  gen="$BUILDS/logs/$label-generate.log" bl="$BUILDS/logs/$label-build.log"
  products="$dd/Build/Products/$config-iphonesimulator"
  if [ -e "$co/.git" ]; then
    git -C "$co" checkout -q -f --detach "$sha" >&2
  else
    git -C "$repo" worktree prune
    git -C "$repo" worktree add -q --detach "$co" "$sha" >&2
  fi
  # Generated once per commit: the beta build after the production one at the same commit skips it.
  if [ "$(cat "$co.generated" 2>/dev/null)" = "$sha" ]; then
    log "$label: user scripts and project already generated at $short"
  else
    rm -f "$co.generated"
    generate "$label" "$co" "$gen" "$short"
    echo "$sha" >"$co.generated"
  fi
  log "$label: building scheme $scheme, $config ($bl)"
  ( cd "$co" && xcodebuild -scheme "$scheme" -project firefox-ios/Client.xcodeproj -configuration "$config" \
      -destination "id=$sim" -clonedSourcePackagesDirPath firefox-ios/SourcePackages \
      -derivedDataPath "$dd" -skipMacroValidation -skipPackagePluginValidation build >"$bl" 2>&1 ) \
    || { grep -E "error:|BUILD FAILED" "$bl" | tail -20 >&2; die "$label: build failed"; }

  local missing
  missing=$(missing_scripts "$products/Client.app")
  [ -z "$missing" ] || die "$label: the app lacks user scripts: $(echo $missing)"
  local bundle expected
  bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$products/Client.app/Info.plist")
  case "$label" in *-beta) expected="$BETA_BUNDLE_ID" ;; *) expected="$BUNDLE_ID" ;; esac
  [ "$bundle" = "$expected" ] || die "$label: built $bundle, expected $expected"
  out="$BUILDS/apps/$label-$short"
  rm -rf "$out"; mkdir -p "$out"
  cp -R "$products/Client.app" "$out/"
  echo "$sha" >"$out/commit"
  echo "$scheme $config" >"$out/scheme"
  date +%Y-%m-%d >"$out/built"
  if [ $keep = 0 ]; then
    rm -rf "$dd/Build/Intermediates.noindex" "$dd/Build/Products" "$dd/Index.noindex" "$dd/Logs"
  fi
  # Keep the two newest apps per label.
  app_dirs "$label" | tail -n +3 | while read -r old; do rm -rf "$old"; done
  log "$label: built $short; $(df -h / | awk 'NR==2 {print $4}') free"
  printf '%s\t%s\t%s\tbuilt\n' "$label" "$sha" "$out/Client.app"
}

for spec in "${specs[@]}"; do
  build_one "${spec%%=*}" "${spec#*=}"
done
