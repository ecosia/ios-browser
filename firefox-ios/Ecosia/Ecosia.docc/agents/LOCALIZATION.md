# Localization

All user-facing text must be localised. Debug and developer-only text must not be. Strings are managed in **Transifex**, and English (`en`) is the source language.

## Adding a String

1. Check `firefox-ios/Ecosia/L10N/String.swift` first: the key may already exist. Reuse an existing Firefox string when it already covers the concept.
2. Add the key to the `Key` enum in `firefox-ios/Ecosia/L10N/String.swift`.
3. Add the English value to `firefox-ios/Ecosia/L10N/en.lproj/Ecosia.strings` only. The translation workflow brings in the other languages.
4. Use it with `String.localized(.key)` (UIKit) or `EcosiaText(.key)` (SwiftUI).

Never add `MZLocalizedString` entries to `firefox-ios/Shared/Strings.swift` for Ecosia UI. That file is Firefox's string catalogue.

## Details

- `Ecosia.strings` and `Plurals.stringsdict` are UTF-8 without a BOM so GitHub can show their diffs. Keep that encoding (CI checks it).
- Markdown in a string: render it with `EcosiaText`, which parses markdown.
- Plurals: `String.localizedPlural(.key, num: count)` with an entry in `Plurals.stringsdict`.
- The full Transifex workflow is in the Translations section of [README.md](../README.md#translations).
