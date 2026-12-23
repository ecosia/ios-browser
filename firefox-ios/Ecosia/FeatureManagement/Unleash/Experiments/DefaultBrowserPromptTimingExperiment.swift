// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

public enum DefaultBrowserPromptTimingVariant: String, CaseIterable {
    case control
    case variantA = "variant_a"
    case variantB = "variant_b"
}

public struct DefaultBrowserPromptTimingExperiment: UnleashExperiment {
    public typealias Variant = DefaultBrowserPromptTimingVariant
    public static var toggle: Unleash.Toggle.Name { .defaultBrowserPromptTiming }

    private init() {}

    /// Searches made before the prompt can show.
    public static var requiredSearchCount: Int {
        requiredSearchCount(for: variant)
    }

    static func requiredSearchCount(for variant: Variant?) -> Int {
        switch variant {
        case .variantA: return 0
        case .variantB: return 3
        case .control, nil: return 51
        }
    }
}
