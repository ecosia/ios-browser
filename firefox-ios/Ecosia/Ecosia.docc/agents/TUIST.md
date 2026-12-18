# Tuist Project Generation

Tuist generates `firefox-ios/Client.xcodeproj`, which lists source files explicitly. A new file on disk isn't compiled until the project is regenerated, and the project must never be edited by hand.

## When to Run

Run `./tuist-setup.sh` from the repository root after you:

- create a Swift file anywhere under `firefox-ios/`
- add an asset catalogue or other resource
- add a directory that should belong to a target

## Source Globs per Target

| Target | Glob |
| --- | --- |
| `Client` (app) | `Client/**/*.{swift,h,m}` |
| `Ecosia` (framework) | `Ecosia/**/*.{h,swift}` |
| `EcosiaTests` | defined in `Targets+Tests.swift` |

## Verifying a New File Is Registered

```sh
grep "MyNewFile.swift" firefox-ios/Client.xcodeproj/project.pbxproj
```

It should appear twice: once as a `PBXFileReference` and once as a `PBXBuildFile` in the Sources phase.

If the file's symbols are already in DerivedData from an earlier build, an incremental build can succeed even when the file isn't registered. Check with a clean build.

## Configuration

All in `firefox-ios/Tuist/ProjectDescriptionHelpers/`:

- `Targets+Frameworks.swift`: Ecosia framework target
- `Targets+Client.swift`: Client app target
- `Targets+Tests.swift`: test targets
- `Schemes+Ecosia.swift`: schemes, their unit test targets and skipped tests
