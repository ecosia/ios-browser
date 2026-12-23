// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

public enum NTPKeyboardUpVariant: String, CaseIterable {
    case control
    case variantA = "variant_a"
    case variantB = "variant_b"
}

public struct NTPKeyboardUpExperiment: UnleashExperiment {
    public typealias Variant = NTPKeyboardUpVariant
    public static var toggle: Unleash.Toggle.Name { .ntpKeyboardUp }

    private init() {}

    public static var focusesSearchOnNTP: Bool {
        variant == .variantA || variant == .variantB
    }

    public static var returnsToNTPAfterTimeAway: Bool {
        variant == .variantB
    }
}
