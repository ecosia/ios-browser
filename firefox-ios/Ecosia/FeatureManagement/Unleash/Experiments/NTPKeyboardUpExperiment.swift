// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

public enum NTPKeyboardUpVariant: String, CaseIterable {
    case control
    case variantA = "variant_a"
    case variantB = "variant_b"
}

public struct NTPKeyboardUpExperiment {

    private init() {}

    static let debugVariantOverrideKey = "NTPKeyboardUpExperimentDebugVariantOverride"

    /// `nil` when the user is not enrolled, which behaves like control.
    public static var variant: NTPKeyboardUpVariant? {
        if let debugVariantOverride {
            return debugVariantOverride
        }
        guard Unleash.isEnabled(.ntpKeyboardUp) else { return nil }
        return NTPKeyboardUpVariant(rawValue: Unleash.getVariant(.ntpKeyboardUp).name)
    }

    public static var focusesSearchOnNTP: Bool {
        variant == .variantA || variant == .variantB
    }

    public static var returnsToNTPAfterTimeAway: Bool {
        variant == .variantB
    }

    /// Forces a variant locally for QA; analytics keep reporting the Unleash assignment.
    public static var debugVariantOverride: NTPKeyboardUpVariant? {
        get {
            UserDefaults.standard.string(forKey: debugVariantOverrideKey).flatMap(NTPKeyboardUpVariant.init(rawValue:))
        }
        set {
            UserDefaults.standard.set(newValue?.rawValue, forKey: debugVariantOverrideKey)
        }
    }
}
