// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

public enum WelcomeSignInSkipVariant: String, CaseIterable {
    case control
    case variantA = "variant_a"
    case variantB = "variant_b"
}

/// How the welcome screen lets people skip sign-in.
public enum WelcomeSkipStyle: Equatable {
    case maybeLater
    case closeButton
    case maybeLaterWithConfirmation
}

public struct WelcomeSignInSkipExperiment: UnleashExperiment {
    public typealias Variant = WelcomeSignInSkipVariant
    public static var toggle: Unleash.Toggle.Name { .welcomeSignInSkip }

    private init() {}

    public static var skipStyle: WelcomeSkipStyle {
        switch variant {
        case .variantA: return .closeButton
        case .variantB: return .maybeLaterWithConfirmation
        case .control, nil: return .maybeLater
        }
    }
}
