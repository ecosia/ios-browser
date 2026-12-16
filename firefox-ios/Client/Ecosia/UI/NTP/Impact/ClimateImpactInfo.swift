// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import UIKit
import Ecosia

/// Literal row content for snapshot tests so references stay stable across locales and live counters.
struct NTPImpactSnapshotRow {
    let info: ClimateImpactInfo
    let title: String
    let subtitle: String
}

enum ClimateImpactInfo: Equatable {
    case totalTrees(value: Int)
    case totalInvested(value: Int)

    func title(numberFormat: Locale = .ecosiaNumberFormat) -> String {
        switch self {
        case .totalTrees(let value):
            return NumberFormatter.ecosiaDecimal(locale: numberFormat)
                .string(from: .init(integerLiteral: value)) ?? ""
        case .totalInvested(let value):
            return NumberFormatter.ecosiaCurrency(locale: numberFormat)
                .string(from: .init(integerLiteral: value)) ?? ""
        }
    }

    var subtitle: String {
        switch self {
        case .totalTrees:
            return .localized(.treesPlantedByEcosia)
        case .totalInvested:
            return .localized(.fundingClimateProjects)
        }
    }

    func accessibilityLabel(numberFormat: Locale = .ecosiaNumberFormat) -> String {
        switch self {
        case .totalTrees(let value):
            return value.spelledOut(locale: numberFormat) + " " + .localized(.treesPlantedByEcosia)
        case .totalInvested(let value):
            return value.spelledOut(locale: numberFormat) + " " + .localized(.fundingClimateProjects)
        }
    }

    var accessibilityIdentifier: String? {
        switch self {
        case .totalTrees:
            EcosiaAccessibilityIdentifiers.NTP.ClimateImpact.totalTreesCount
        case .totalInvested:
            EcosiaAccessibilityIdentifiers.NTP.ClimateImpact.totalInvestedCount
        }
    }

    var image: UIImage? {
        switch self {
        case .totalTrees:
            return .ecosia(named: "tree-care")?.withRenderingMode(.alwaysTemplate)
        case .totalInvested:
            return nil
        }
    }

    /// Deep-link destination for tapping this counter tile.
    /// Opens in the current tab (not a new tab) per the design spec.
    var destinationURL: URL? {
        let urlProvider = EcosiaEnvironment.current.urlProvider
        switch self {
        case .totalTrees:
            return urlProvider.trees
        case .totalInvested:
            return urlProvider.financialReports
        }
    }

    var imageAccessibilityIdentifier: String? {
        switch self {
        case .totalTrees:
            EcosiaAccessibilityIdentifiers.NTP.ClimateImpact.totalTreesImage
        case .totalInvested:
            EcosiaAccessibilityIdentifiers.NTP.ClimateImpact.totalInvestedImage
        }
    }

    /// Created to be used for comparison without taking the associated types arguments into consideration.
    var rawValue: Int {
        switch self {
        case .totalTrees:
            return 1
        case .totalInvested:
            return 2
        }
    }
}

extension Int {
    fileprivate func spelledOut(locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .spellOut
        return formatter.string(from: .init(integerLiteral: self)) ?? ""
    }
}
