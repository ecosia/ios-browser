#!/bin/bash
# Builds, unit-tests and lints the current checkout the way CI's merge tests do.
# Exit codes: 0 ok, 1 project generation or build failed, 2 tests failed, 3 lint failed,
# 4 a feature decision does not hold on some Nimbus channel (check-feature-config.sh),
# 5 the upgrade test plan is malformed or incomplete (test_plan.py --check),
# 6 an image name has no asset (missing_image_assets.py).
set -uo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root" || exit 1
logs="${VERIFY_LOG_DIR:-$root/build/verify}"
mkdir -p "$logs"
rm -rf "$logs/TestResults.xcresult"

common=(
  -scheme Ecosia
  -project firefox-ios/Client.xcodeproj
  -configuration Testing
  -enableCodeCoverage NO
  -destination 'platform=iOS Simulator,name=iPhone 17'
  -clonedSourcePackagesDirPath firefox-ios/SourcePackages
  -derivedDataPath DerivedData
  # The upgrade brings the ModifiedCopy macro package; without this flag Xcode stops until the macro
  # is trusted interactively. CI's perform_unit_tests needs the same flag on upgrade/firefox.
  -skipMacroValidation
)

# Tests that fail on main as well under Xcode 27 (CI runs Xcode 26.6, where they pass): their Mirror
# lookup of the `_theme` @State storage finds nothing. Excluded locally only; the scheme keeps them.
skip_tests=()
# No pipe: under pipefail, `head` closing early can fail the pipeline and drop the skips.
if [[ "$(xcodebuild -version)" == "Xcode 27"* ]]; then
  skip_tests=(
    -skip-testing:EcosiaTests/EcosiaAIChatButtonThemeTests/testIntegrationWithButton
    -skip-testing:EcosiaTests/FeedbackThemeTests/testIntegrationWithFeedbackView
  )
fi

# Regenerate the project first, as CI does: a sync can change the Tuist manifests (targets, schemes,
# skip lists), and building the old generated project would test something CI never builds.
echo "verify: generating the project (log: $logs/generate.log)"
./tuist-setup.sh --no-open --skip-bootstrap > "$logs/generate.log" 2>&1 || { echo "verify: project generation failed"; exit 1; }

echo "verify: building (log: $logs/build.log)"
xcodebuild "${common[@]}" build-for-testing > "$logs/build.log" 2>&1 || { echo "verify: build failed"; exit 1; }

echo "verify: testing (log: $logs/test.log)"
# CI's fresh simulators run in en_US; pin it so a local simulator's locale (for example en_IT,
# which Merino does not support) cannot change test results.
xcodebuild "${common[@]}" -testLanguage en -testRegion US ${skip_tests[@]+"${skip_tests[@]}"} \
  -resultBundlePath "$logs/TestResults.xcresult" test-without-building \
  > "$logs/test.log" 2>&1 || { echo "verify: tests failed"; exit 2; }

echo "verify: linting (log: $logs/lint.log)"
swiftlint --strict --quiet > "$logs/lint.log" 2>&1 || { echo "verify: lint failed"; exit 3; }

# The unit tests only see the developer channel; this checks the feature decisions on beta and release
# too, with the nimbus-fml binary the build above cached.
echo "verify: checking the feature decisions on every channel (log: $logs/feature-config.log)"
firefox-ios/EcosiaUpgrade/tools/check-feature-config.sh > "$logs/feature-config.log" 2>&1 \
  || { echo "verify: feature configuration check failed"; exit 4; }

echo "verify: checking the upgrade test plan (log: $logs/test-plan.log)"
firefox-ios/EcosiaUpgrade/tools/test_plan.py --check > "$logs/test-plan.log" 2>&1 \
  || { echo "verify: test plan check failed"; exit 5; }

# A name without an asset builds and passes the tests, then draws no icon (MOB-5309). It checks the
# work tree, so uncommitted assets count.
echo "verify: checking every image name has an asset (log: $logs/image-assets.log)"
python3 -I firefox-ios/EcosiaUpgrade/tools/missing_image_assets.py --worktree > "$logs/image-assets.log" 2>&1 \
  || { echo "verify: image asset check failed"; exit 6; }

echo "verify: OK"
