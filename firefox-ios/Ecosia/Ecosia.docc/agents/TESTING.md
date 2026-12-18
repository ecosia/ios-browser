# Testing

> Full snapshot testing guide for humans: [SNAPSHOT_TESTING_WIKI.md](../SNAPSHOT_TESTING_WIKI.md)

## Requirements

- **MANDATORY**: Include tests when writing new code or implementing features
- Use Given/When/Then structure with minimal, relevant comments only
- Write unit tests using XCTest for business logic
- Place tests in `firefox-ios/EcosiaTests/` with clear file organization
- Place mocks in `firefox-ios/EcosiaTests/Mocks/`
- Test targets and skipped tests: `firefox-ios/Tuist/ProjectDescriptionHelpers/Schemes+Ecosia.swift` (there is no `.xctestplan`)

## Unit Tests

- Create testable implementations with injectable dependencies
- For protocol default implementations: verify actual dependencies are called, not mock call counts
- Test all accessibility features and edge cases
- Test performance scenarios and memory usage
- Follow TDD principles where appropriate

## Snapshot Tests

- Use `SnapshotBaseTests` base class with proper theme setup
- Config: `firefox-ios/EcosiaTests/SnapshotTests/snapshot_configuration.json`
- See `firefox-ios/Ecosia/Ecosia.docc/SNAPSHOT_TESTING_WIKI.md` for full guide and the **coverage map**
- **When you change snapshot-covered UI** (see `firefox-ios/EcosiaTests/SnapshotTests/snapshot_coverage.json` and the [coverage map](../SNAPSHOT_TESTING_WIKI.md#snapshot-coverage-map)), update or add snapshot tests and record references in the `SnapshotArtifacts` submodule in the same PR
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

## Analytics Testing

- `Analytics.shared` must not be reassigned outside tests (SwiftLint custom rule)

## Running Tests

- Run via Xcode: `Cmd+U` with the **EcosiaBeta** scheme, or from the terminal with the `xcodebuild test` command in [COMMANDS.md](./COMMANDS.md#tests)
- CI runs tests via GitHub Actions
