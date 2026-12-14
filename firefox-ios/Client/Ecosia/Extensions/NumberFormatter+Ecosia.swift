// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

extension NumberFormatter {
    /// Formats a euro amount in the standard format of `appLanguage`, e.g. "€106,064,450" (en) or "106.064.450 €" (de).
    static func ecosiaCurrency(appLanguage: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = .ecosiaNumberFormat(appLanguage: appLanguage)
        formatter.numberStyle = .currency
        formatter.currencyCode = "EUR"
        formatter.maximumFractionDigits = 0
        return formatter
    }

    /// Formats a whole number in the standard format of `appLanguage`, e.g. "249,631,817" (en) or "249.631.817" (de).
    static func ecosiaDecimal(appLanguage: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = .ecosiaNumberFormat(appLanguage: appLanguage)
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }
}

extension Locale {
    /// The locale whose number format the app shows for `appLanguage`.
    /// Only the language counts: the device region and regional variants (de-AT, nl-BE) are ignored.
    static func ecosiaNumberFormat(appLanguage: String) -> Locale {
        let components = Locale.components(fromIdentifier: appLanguage)
        let languageCode = components[NSLocale.Key.languageCode.rawValue] ?? "en"
        return Locale(identifier: languageCode)
    }
}
