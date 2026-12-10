# Testing

> Full snapshot testing guide for humans: [Ecosia/Ecosia.docc/SNAPSHOT_TESTING_WIKI.md](../SNAPSHOT_TESTING_WIKI.md)

## Requirements

- **MANDATORY**: Include tests when writing new code or implementing features
- Use Given/When/Then structure with minimal, relevant comments only
- Write unit tests using XCTest for business logic
- Place tests in `firefox-ios/EcosiaTests/` with clear file organization (see [Where tests go](#where-tests-go))
- Place mocks in `firefox-ios/EcosiaTests/Mocks/`
- Test plan: `firefox-ios/EcosiaTests/UnitTest.xctestplan`

## Where tests go

Firefox's test files are upstream code: every test Ecosia adds to one is a merge conflict waiting for the next upgrade.

1. A new test goes in `firefox-ios/EcosiaTests/`. It runs inside the Client app with `@testable import Client`, and compiles Firefox's shared mocks (`ClientTests/Mocks`, `DependencyInjection`, `Coordinators/Mocks` and the files listed in `Targets+Tests.swift`).
2. If it needs something only a Firefox test target has (a mock kept next to a feature's tests, such as the translations test doubles), it goes in an Ecosia folder inside that target: `ClientTests/EcosiaClientTests/`, `SharedTests/EcosiaSharedTests/`, or `BrowserKit/Tests/<Module>Tests/Ecosia<Module>Tests/`. The targets' globs pick these folders up, so neither the Tuist manifest nor `Package.swift` changes.
3. Edit a Firefox test in place, with an `// Ecosia:` comment, only when Ecosia changed what that Firefox test checks. Comment out the Firefox assertion (or test) and put Ecosia's below it.

Name Ecosia test classes and files `Ecosia<Subject>Tests`. Don't add test methods, helpers or mocks to Firefox's test files for Ecosia-only behaviour.

## Unit Tests

- Create testable implementations with injectable dependencies
- For protocol default implementations: verify actual dependencies are called, not mock call counts
- Test all accessibility features and edge cases
- Test performance scenarios and memory usage
- Follow TDD principles where appropriate

## Snapshot Tests

- Use `SnapshotBaseTests` base class with proper theme setup
- Config: `firefox-ios/EcosiaTests/SnapshotTests/snapshot_configuration.json`
- See `Ecosia/Ecosia.docc/SNAPSHOT_TESTING_WIKI.md` for full guide and the **coverage map**
- **When you change snapshot-covered UI** (see `firefox-ios/EcosiaTests/SnapshotTests/snapshot_coverage.json` and the [coverage map](Ecosia/Ecosia.docc/SNAPSHOT_TESTING_WIKI.md#snapshot-coverage-map)), update or add snapshot tests and record references in the `SnapshotArtifacts` submodule in the same PR
- PR CI runs `check_snapshot_updates.sh` against `snapshot_coverage.json` (bypass with the `skip-snapshot-check` label when there is no visual impact)

### Recording references

```bash
SNAPSHOT_TESTING_RECORD=all ./perform_snapshot_tests.sh \
  EcosiaTests/SnapshotTests/snapshot_configuration.json \
  EcosiaTests/SnapshotTests/environment.json \
  EcosiaTests/Results \
  EcosiaSnapshotTests
```

After adding a new snapshot test file, run `sh tuist-setup.sh` from the repo root, then commit both the parent repo and the `SnapshotArtifacts` submodule.

## UI Tests

- Target `EcosiaUITests` (`firefox-ios/EcosiaUITests/`), scheme **EcosiaUITests**. CI runs it after the unit tests in the merge tests (`.github/actions/perform_ui_tests`).
- They are the upgrade test-plan flows marked `automated: <Class>/<testMethod>` in `firefox-ios/EcosiaUpgrade/test-plan/areas/`. Convert a flow when it's stable and needs no visual judgment; keep the flow, and change its runner.
- Subclass `EcosiaUITestCase`: it launches a fresh install (`launch(language:showsWelcome:)`) and finds elements by accessibility identifier. Add a missing identifier to `EcosiaAccessibilityIdentifiers` rather than matching on text, which changes with the locale.
- Load pages from the app's local web server (`testPageURL("<file in test-fixtures/>")`), not the network. Its port is random per test, since simulators share the Mac's ports.
- Run: `xcodebuild -scheme EcosiaUITests -project firefox-ios/Client.xcodeproj -configuration Testing -destination 'platform=iOS Simulator,name=iPhone 17' test`

## Analytics Testing

- `Analytics.shared` must not be reassigned outside tests (SwiftLint custom rule)

## Running Tests

- Run via Xcode: `Cmd+U` with the **EcosiaBeta** scheme
- CI runs tests via GitHub Actions
