// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Redux
import XCTest
import Common
@testable import Client

@MainActor
final class LeadingPageActionsBuilderTests: XCTestCase {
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

    // MARK: - Editing / homepage guards

    func testGetActions_whenEditing_returnsNoActions() {
        let actions = subject(isEditing: true, isHomepage: false)

        XCTAssertTrue(actions.isEmpty)
    }

    func testGetActions_whenHomepage_returnsNoActions() {
        let actions = subject(isEditing: false, isHomepage: true)

        XCTAssertTrue(actions.isEmpty)
    }

    func testGetActions_whenRealWebsite_returnsShareAction() {
        let actions = subject(isEditing: false, isHomepage: false)

        XCTAssertEqual(actions.count, 1)
        XCTAssertEqual(actions[0].actionType, .share)
    }

    func testGetActions_withNoTranslationConfiguration_doesNotReturnTranslateAction() {
        let actions = subject(translationConfiguration: nil)

        XCTAssertEqual(actions.count, 1)
        XCTAssertEqual(actions[0].actionType, .share)
    }

    // MARK: - Alternative location color

    func testGetActions_whenHasAlternativeLocationColorTrue_disablesCustomColorOnShareAction() {
        let actions = subject(hasAlternativeLocationColor: true)

        XCTAssertEqual(actions[0].actionType, .share)
        XCTAssertEqual(actions[0].hasCustomColor, false)
    }

    func testGetActions_whenHasAlternativeLocationColorFalse_enablesCustomColorOnShareAction() {
        let actions = subject(hasAlternativeLocationColor: false)

        XCTAssertEqual(actions[0].actionType, .share)
        XCTAssertEqual(actions[0].hasCustomColor, true)
    }

    // MARK: - Translation feature flag / user setting

    func testGetActions_whenTranslationFeatureEnabled_butUserSettingDisabled_doesNotReturnTranslateAction() {
        setTranslationsFeatureEnabled(enabled: true)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, isUserSettingEnabled: false, state: .inactive)

        let actions = subject(translationConfiguration: config)

        XCTAssertEqual(actions.count, 1)
        XCTAssertFalse(actions.contains { $0.actionType == .translate })
    }

    func testGetActions_whenTranslationFeatureFlagDisabled_doesNotReturnTranslateAction() {
        setTranslationsFeatureEnabled(enabled: false)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, isUserSettingEnabled: true, state: .inactive)

        let actions = subject(translationConfiguration: config)

        XCTAssertEqual(actions.count, 1)
        XCTAssertFalse(actions.contains { $0.actionType == .translate })
    }

    func testGetActions_whenTranslationFeatureAndUserSettingEnabled_returnsTranslateAction() {
        setTranslationsFeatureEnabled(enabled: true)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, isUserSettingEnabled: true, state: .inactive)

        let actions = subject(translationConfiguration: config)

        XCTAssertEqual(actions.count, 2)
        XCTAssertEqual(actions[0].actionType, .share)
        XCTAssertEqual(actions[1].actionType, .translate)
    }

    // MARK: - Translation icon state

    func testGetActions_withInactiveState_returnsInactiveIcon() {
        setTranslationsFeatureEnabled(enabled: true)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, state: .inactive)

        let actions = subject(translationConfiguration: config)
        let translateAction = actions[1]

        XCTAssertEqual(translateAction.actionType, .translate)
        XCTAssertEqual(translateAction.iconName, StandardImageIdentifiers.Medium.translate)
        XCTAssertFalse(translateAction.isSelected)
        XCTAssertFalse(translateAction.loadingConfig!.isLoading)
    }

    func testGetActions_withLoadingState_returnsLoadingIcon() {
        setTranslationsFeatureEnabled(enabled: true)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, state: .loading)

        let actions = subject(translationConfiguration: config)
        let translateAction = actions[1]

        XCTAssertEqual(translateAction.actionType, .translate)
        XCTAssertNil(translateAction.iconName)
        XCTAssertTrue(translateAction.loadingConfig!.isLoading)
    }

    func testGetActions_withActiveState_returnsActiveIcon() {
        setTranslationsFeatureEnabled(enabled: true)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, state: .active)

        let actions = subject(translationConfiguration: config)
        let translateAction = actions[1]

        XCTAssertEqual(translateAction.actionType, .translate)
        /* Ecosia: The active state is the globe in Ecosia's lime
        XCTAssertEqual(translateAction.iconName, ImageIdentifiers.Translations.translationActive)
         */
        XCTAssertEqual(translateAction.iconName, ImageIdentifiers.Translations.translationActiveEcosia)
        XCTAssertTrue(translateAction.isSelected)
        XCTAssertFalse(translateAction.loadingConfig!.isLoading)
    }

    // Ecosia: The lime globe is used with and without the Nova design, and keeps its own colours
    func testGetActions_withActiveState_usesEcosiaGlobeInOriginalColours() {
        setTranslationsFeatureEnabled(enabled: true)
        let config = TranslationConfiguration(prefs: mockProfile.prefs, state: .active)

        for isNovaDesignEnabled in [false, true] {
            let translateAction = subject(translationConfiguration: config, isNovaDesignEnabled: isNovaDesignEnabled)[1]

            XCTAssertEqual(translateAction.iconName, ImageIdentifiers.Translations.translationActiveEcosia)
            XCTAssertFalse(translateAction.templateModeForImage)
        }
    }

    // Ecosia: The lime globe asset must ship in the app's bundle
    func testEcosiaTranslationActiveGlobe_isInAppBundle() {
        XCTAssertNotNil(UIImage(named: ImageIdentifiers.Translations.translationActiveEcosia))
    }

    // Ecosia: The globe is Grellow 500 in light appearance and Grellow 100 (`brandFeatured`) in dark
    func testEcosiaTranslationActiveGlobe_usesLimeForEachAppearance() throws {
        let expectedRGB: [UIUserInterfaceStyle: [Int]] = [
            .light: [0x6F, 0x7D, 0x38],
            .dark: [0xD7, 0xEB, 0x80]
        ]

        for (style, expected) in expectedRGB {
            let image = try XCTUnwrap(UIImage(
                named: ImageIdentifiers.Translations.translationActiveEcosia,
                in: .main,
                compatibleWith: UITraitCollection(userInterfaceStyle: style)
            ))
            let pixel = try XCTUnwrap(globeStrokePixelRGB(of: image))

            for (channel, value) in pixel.enumerated() {
                XCTAssertEqual(value, expected[channel], accuracy: 3, "channel \(channel), style \(style.rawValue)")
            }
        }
    }

    // MARK: - Helpers

    // Ecosia: Renders the 24pt icon and reads a pixel on the globe's outer ring, where it meets the equator
    private func globeStrokePixelRGB(of image: UIImage) -> [Int]? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 4
        format.opaque = false
        let size = CGSize(width: 24, height: 24)
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let cgImage = rendered.cgImage else { return nil }

        var rgba = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(
            data: &rgba,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        // The point (2.9, 12) in points: x = 2.9 * 4, y = 12 * 4, drawn so it lands on the 1×1 context
        context.translateBy(x: -2.9 * 4, y: -(CGFloat(cgImage.height) - 12 * 4))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height))
        guard rgba[3] == 255 else { return nil }
        return rgba.prefix(3).map { Int($0) }
    }

    private func setTranslationsFeatureEnabled(enabled: Bool) {
        FxNimbus.shared.features.translationsFeature.with { _ in
            return TranslationsFeature(enabled: enabled)
        }
    }

    private func subject(
        translationConfiguration: TranslationConfiguration? = nil,
        isEditing: Bool = false,
        isHomepage: Bool = false,
        isLoading: Bool? = nil,
        hasAlternativeLocationColor: Bool = false,
        isNovaDesignEnabled: Bool = false
    ) -> [ToolbarActionConfiguration] {
        LeadingPageActionsBuilder.getActions(
            translationConfiguration: translationConfiguration,
            isEditing: isEditing,
            isHomepage: isHomepage,
            isLoading: isLoading,
            hasAlternativeLocationColor: hasAlternativeLocationColor,
            isNovaDesignEnabled: isNovaDesignEnabled
        )
    }
}
