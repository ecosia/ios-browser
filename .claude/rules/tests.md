---
paths:
  - "firefox-ios/EcosiaTests/**"
---

# Ecosia tests

- Given/When/Then structure; the test name carries the intent. Mocks go in `firefox-ios/EcosiaTests/Mocks/`.
- Run `./tuist-setup.sh` after adding a test file.
- Changing snapshot-covered UI means updating snapshot tests and `SnapshotArtifacts` references in the same PR.

Details and commands: `firefox-ios/Ecosia/Ecosia.docc/agents/TESTING.md`
