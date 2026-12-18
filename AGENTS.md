# Coding Agent Instructions

Ecosia iOS Browser: a fork of Mozilla Firefox iOS with Ecosia customisations layered on top. Swift, SwiftUI and UIKit, MVVM. Built with Tuist, Xcode, SwiftLint and webpack (user scripts).

All paths are relative to the repository root. The Ecosia framework lives in `firefox-ios/Ecosia/`.

## Before any change

1. **Check ownership.** `firefox-ios/Ecosia/`, `firefox-ios/Client/Ecosia/` and `firefox-ios/EcosiaTests/` are Ecosia-owned. Everything else is Firefox core: ask before editing it, and mark the change as described in [ARCHITECTURE.md](firefox-ios/Ecosia/Ecosia.docc/agents/ARCHITECTURE.md).
2. **Read the `README.md`** in the directory you're changing, if there is one.
3. **Reuse before adding.** Search `firefox-ios/Ecosia/Core/`, `firefox-ios/Ecosia/Extensions/` and `firefox-ios/Ecosia/Helpers/` for an existing implementation.
4. **Open the topic doc** that matches the task (table below). Don't load them all.

## Rules

### Always

- Make the minimum change. Don't refactor unrelated code.
- Add or update tests when behaviour changes, then run lint and tests (commands below).
- Start every new Swift file with the MPL-2.0 header (SwiftLint `file_header`):
  ```swift
  // This Source Code Form is subject to the terms of the Mozilla Public
  // License, v. 2.0. If a copy of the MPL was not distributed with this
  // file, You can obtain one at http://mozilla.org/MPL/2.0/
  ```
- Run `./tuist-setup.sh` after adding a Swift file, resource or directory.
- Wait for the user's confirmation before committing or pushing.

### Ask first

- Editing Firefox core files or the `BrowserKit/` package
- Adding a dependency, or changing CI workflows or `.aikido`
- Schema or API changes
- Writing new documentation, quickstarts or ADRs

### Never

- Commit secrets, API keys or credentials
- Edit `firefox-ios/Client.xcodeproj` by hand. Tuist generates it.
- Add Ecosia strings to Firefox's `firefox-ios/Shared/Strings.swift`
- Reassign `Analytics.shared` outside tests (SwiftLint `reassign_analytics_instance`)
- Force unwrap (`!`) outside tests and IBOutlets
- Remove or skip a failing test instead of fixing the cause
- Create summary or next-steps files. Summarise in chat.

### Comments

Default to none. Comment only a non-obvious *why* (a constraint, a failure mode, a trade-off), in a single line. Never restate the code, narrate the change, or mention anything that doesn't exist on `main`. Tests follow the same rules: the test name carries the intent. In Firefox core files the `// Ecosia: <reason>` marker is required.

## Commands

```sh
./tuist-setup.sh                       # Regenerate the project after adding files
swiftlint lint --strict <changed files>  # Lint like CI
xcodebuild test -project firefox-ios/Client.xcodeproj -scheme EcosiaBeta \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:EcosiaTests            # Drop -only-testing to run every unit test target
```

## Topic docs

| If you are… | Read |
| --- | --- |
| Editing a Firefox core file, or deciding where new code belongs | [ARCHITECTURE.md](firefox-ios/Ecosia/Ecosia.docc/agents/ARCHITECTURE.md) |
| Building UI, theming, or adding logging or analytics | [SWIFT.md](firefox-ios/Ecosia/Ecosia.docc/agents/SWIFT.md) |
| Writing or running tests, or changing snapshot-covered UI | [TESTING.md](firefox-ios/Ecosia/Ecosia.docc/agents/TESTING.md) |
| Adding or changing user-facing text | [LOCALIZATION.md](firefox-ios/Ecosia/Ecosia.docc/agents/LOCALIZATION.md) |
| Adding a file, resource or target | [TUIST.md](firefox-ios/Ecosia/Ecosia.docc/agents/TUIST.md) |
| Changing dependencies, lockfiles, CI workflows or `.aikido`, or triaging an Aikido finding | [SECURITY.md](firefox-ios/Ecosia/Ecosia.docc/agents/SECURITY.md) |
| Committing, naming a branch or PR, or reviewing a PR | [CODEREVIEW.md](firefox-ios/Ecosia/Ecosia.docc/agents/CODEREVIEW.md) |
| Bootstrapping, building user scripts, or looking for another script or CI job | [COMMANDS.md](firefox-ios/Ecosia/Ecosia.docc/agents/COMMANDS.md) |
| Writing async code, actors or `Sendable` types, or migrating to Swift 6 | [swift-concurrency skill](.cursor/skills/swift-concurrency/SKILL.md) |
