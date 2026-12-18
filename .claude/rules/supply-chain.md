---
paths:
  - ".github/**"
  - ".circleci/**"
  - ".aikido"
  - "**/Package.swift"
  - "**/Package.resolved"
  - "package.json"
  - "package-lock.json"
  - "Gemfile"
  - "Gemfile.lock"
---

# Dependencies and CI

- Ask the user before adding a dependency, changing `.aikido`, or changing a CI workflow.
- Pin third-party GitHub Actions to a full commit SHA with a `# vX.Y.Z` comment.
- Never pipe a script from a moving branch into a shell.

Read `firefox-ios/Ecosia/Ecosia.docc/agents/SECURITY.md` before changing anything here.
