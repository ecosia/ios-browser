// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

extension NumberFormatter {
    static func ecosiaCurrency(locale: Locale) -> NumberFormatter {
        ecosiaWholeNumber(style: .currency, currencyCode: "EUR", locale: locale)
    }

    static func ecosiaDecimal(locale: Locale) -> NumberFormatter {
        ecosiaWholeNumber(style: .decimal, locale: locale)
    }

    private static func ecosiaWholeNumber(style: NumberFormatter.Style,
                                          currencyCode: String? = nil,
                                          locale: Locale) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = style
        if let currencyCode {
            formatter.currencyCode = currencyCode
        }
        // Set last: a currency code brings its own fraction digits (2 for EUR).
        formatter.maximumFractionDigits = 0
        return formatter
    }
}
