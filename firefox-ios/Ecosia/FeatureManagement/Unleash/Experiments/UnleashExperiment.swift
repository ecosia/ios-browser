// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// An Unleash experiment whose variant names map to `Variant` cases.
public protocol UnleashExperiment {
    associatedtype Variant: RawRepresentable, CaseIterable, Equatable where Variant.RawValue == String
    static var toggle: Unleash.Toggle.Name { get }
}

public extension UnleashExperiment {

    /// `nil` when the user is not enrolled, which behaves like control.
    static var variant: Variant? {
        if let debugVariantOverride {
            return debugVariantOverride
        }
        guard Unleash.isEnabled(toggle) else { return nil }
        return Variant(rawValue: Unleash.getVariant(toggle).name)
    }

    /// Forces a variant locally for QA; analytics keep reporting the Unleash assignment.
    static var debugVariantOverride: Variant? {
        get {
            UserDefaults.standard.string(forKey: debugVariantOverrideKey).flatMap(Variant.init(rawValue:))
        }
        set {
            UserDefaults.standard.set(newValue?.rawValue, forKey: debugVariantOverrideKey)
        }
    }

    internal static var debugVariantOverrideKey: String {
        "\(toggle.rawValue).debugVariantOverride"
    }
}
