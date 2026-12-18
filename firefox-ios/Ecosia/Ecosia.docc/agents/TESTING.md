# Testing

## Unit Tests

- New code and behaviour changes come with XCTest unit tests.
- Use a Given/When/Then structure. The test name carries the intent, so keep comments minimal.
- Put tests in `firefox-ios/EcosiaTests/` and mocks in `firefox-ios/EcosiaTests/Mocks/`.
- Inject dependencies so code can be tested in isolation.
- For protocol default implementations, check that the real dependencies are called, not mock call counts.
- Run them with the `xcodebuild test` command in [COMMANDS.md](./COMMANDS.md#unit-tests).

## Snapshot Tests

The full guide and the coverage map are in [SNAPSHOT_TESTING_WIKI.md](../SNAPSHOT_TESTING_WIKI.md).

- Subclass `SnapshotBaseTests`, which sets up themes.
- Configuration: `firefox-ios/EcosiaTests/SnapshotTests/snapshot_configuration.json`
- When you change UI listed in `firefox-ios/EcosiaTests/SnapshotTests/snapshot_coverage.json`, update or add snapshot tests and record references in the `SnapshotArtifacts` submodule in the same PR.
- CI runs `check_snapshot_updates.sh` against `snapshot_coverage.json` on every PR. Add the `skip-snapshot-check` label when there's no visual impact.

### Recording references

```bash
SNAPSHOT_TESTING_RECORD=all ./perform_snapshot_tests.sh \
  EcosiaTests/SnapshotTests/snapshot_configuration.json \
  EcosiaTests/SnapshotTests/environment.json \
  EcosiaTests/Results \
  EcosiaSnapshotTests
```

Run it from the repository root; the script switches to `firefox-ios/`, so the paths are relative to that. After adding a new snapshot test file, run `./tuist-setup.sh`, then commit both the parent repo and the `SnapshotArtifacts` submodule.
