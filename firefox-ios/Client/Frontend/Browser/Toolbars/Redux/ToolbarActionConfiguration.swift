// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import ToolbarKit

struct ToolbarActionConfiguration: Equatable, FeatureFlaggable {
    enum ActionType {
        case back
        case forward
        case home
        // Ecosia: History action triggered from the NTP toolbar button
        case history
        case newTab
        case search
        case tabs
        case menu
        case share
        case reload
        case stopLoading
        case trackingProtection
        case locationView
        case readerMode
        case summarizer
        case translate
        case dataClearance
        case cancelEdit
    }

    var actionType: ActionType
    var actionLabel: String?
    var iconName: String?
    var badgeImageName: String?
    // Ecosia: Badge customisation parameters for the incognito icon
    var badgeBundle: Bundle?
    var badgeSize: CGSize?
    var badgeXOffset: CGFloat?
    var badgeYOffset: CGFloat?
    var maskImageName: String?
    var templateModeForImage = true
    var loadingConfig: LoadingConfig?
    var numberOfTabs: Int?
    var isFlippedForRTL = false
    var isEnabled: Bool
    var isSelected = false
    var hasCustomColor = false
    // Ecosia: Circle behind the icon
    var hasCircleBackground = false
    var hasHighlightedColor = true
    var largeContentTitle: String?
    var contextualHintType: String?
    var a11yLabel: String
    var a11yHint: String?
    var a11yId: String
    var a11yCustomActionName: String?

    func canPerformLongPressAction(isShowingTopTabs: Bool?) -> Bool {
        return actionType == .back ||
               actionType == .forward ||
               actionType == .reload ||
               actionType == .newTab ||
               actionType == .readerMode ||
               actionType == .summarizer ||
               (actionType == .tabs && isShowingTopTabs == false)
    }
}
