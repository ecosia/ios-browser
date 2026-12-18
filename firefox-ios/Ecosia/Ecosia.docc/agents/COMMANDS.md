# Development Commands

Run everything from the repository root. The human setup guide is [README.md](../README.md).

## Bootstrap (first-time setup)

```sh
sh ./bootstrap.sh    # Installs hooks, resolves packages, updates content blockers, creates Staging.xcconfig
```

## Build & Run

- Open `firefox-ios/Client.xcodeproj` in Xcode.
- **Ecosia** scheme for development builds, **EcosiaBeta** (`BetaDebug`) for staging builds. Both run the same unit test targets.
- Regenerate the project with `./tuist-setup.sh` after adding files ([TUIST.md](./TUIST.md)).

## Lint

```sh
swiftlint lint --strict <changed files>   # Same rules as CI (.swiftlint.yml + baseline)
swiftlint --strict                        # Whole repository
```

## Unit Tests

```sh
xcodebuild test -project firefox-ios/Client.xcodeproj -scheme EcosiaBeta \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:EcosiaTests
```

Drop `-only-testing` to run every unit test target. The targets and skipped tests are declared in `firefox-ios/Tuist/ProjectDescriptionHelpers/Schemes+Ecosia.swift`; there is no `.xctestplan`. Snapshot tests are covered in [TESTING.md](./TESTING.md).

## User Scripts (JS injected into WKWebView)

```sh
npm run build    # Compiles webpack output into firefox-ios/Client/Assets/ (AllFramesAtDocumentEnd.js etc.)
```

Source: `firefox-ios/Client/Frontend/UserContent/UserScripts/`

## Upstream Merges

```sh
python3 ecosify-strings.py firefox-ios    # Rebrand Mozilla strings after an upstream merge
```

## CI

- **CircleCI**: full builds
- **GitHub Actions**: SwiftLint, unit tests on merge, snapshot tests, snapshot update check, strings encoding check

```sh
./check_snapshot_updates.sh origin/main     # Run the PR snapshot update check locally
./generate_snapshot_coverage_docs.sh        # Regenerate the coverage map after editing snapshot_coverage.json
```
