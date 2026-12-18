---
paths:
  - "**/*.strings"
  - "**/*.stringsdict"
  - "firefox-ios/Ecosia/L10N/**"
  - "firefox-ios/Shared/Strings.swift"
---

# Localization

- Add new keys to `firefox-ios/Ecosia/L10N/String.swift` and English values to `firefox-ios/Ecosia/L10N/en.lproj/Ecosia.strings` only. The translation workflow brings the other languages.
- Never add Ecosia strings to `firefox-ios/Shared/Strings.swift`.
- `Ecosia.strings` and `Plurals.stringsdict` are UTF-8 without a BOM. Keep that encoding.

Details: `firefox-ios/Ecosia/Ecosia.docc/agents/LOCALIZATION.md`
