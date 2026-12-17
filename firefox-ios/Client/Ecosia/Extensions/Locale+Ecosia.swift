// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

extension Locale {
    /// The app's localization, not the device language, so English on a German phone formats like English.
    static var ecosiaNumberFormat: Locale {
        ecosiaNumberFormat(appLanguage: Bundle.main.preferredLocalizations.first)
    }

    /// Keeps only the language code: regional variants (de-AT, nl-BE) show their language's format.
    static func ecosiaNumberFormat(appLanguage: String?) -> Locale {
        let languageCode = appLanguage.flatMap {
            Locale.components(fromIdentifier: $0)[NSLocale.Key.languageCode.rawValue]
        }
        return Locale(identifier: languageCode ?? "en")
    }
}
