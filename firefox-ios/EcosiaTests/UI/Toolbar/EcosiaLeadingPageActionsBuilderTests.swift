// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import Common
@testable import Client
// swiftlint:disable implicitly_unwrapped_optional

@MainActor
final class EcosiaLeadingPageActionsBuilderTests: XCTestCase {
    private var mockProfile: MockProfile!

    override func setUp() async throws {
        try await super.setUp()
        mockProfile = makeProfile()
        DependencyHelperMock().bootstrapDependencies(injectedTabManager: MockTabManager())
    }

    override func tearDown() async throws {
        mockProfile = nil
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    // The lime badge is used with and without the Nova design, and keeps its own colours
    func testGetActions_withActiveState_usesEcosiaBadgeInOriginalColours() {
        FxNimbus.shared.features.translationsFeature.with { _ in
            return TranslationsFeature(enabled: true)
        }
        let config = TranslationConfiguration(prefs: mockProfile.prefs, state: .active)

        for isNovaDesignEnabled in [false, true] {
            let translateAction = LeadingPageActionsBuilder.getActions(
                translationConfiguration: config,
                isEditing: false,
                isHomepage: false,
                isLoading: nil,
                hasAlternativeLocationColor: false,
                isNovaDesignEnabled: isNovaDesignEnabled
            )[1]

            XCTAssertEqual(translateAction.iconName, ImageIdentifiers.Translations.translationActiveEcosia)
            XCTAssertFalse(translateAction.templateModeForImage)
        }
    }

    // The badge asset must ship in the app's bundle
    func testEcosiaTranslationActiveBadge_isInAppBundle() {
        XCTAssertNotNil(UIImage(named: ImageIdentifiers.Translations.translationActiveEcosia))
    }
}
// swiftlint:enable implicitly_unwrapped_optional
