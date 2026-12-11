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

    // The lime globe is used with and without the Nova design, and keeps its own colours
    func testGetActions_withActiveState_usesEcosiaGlobeInOriginalColours() {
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

    // The lime globe asset must ship in the app's bundle
    func testEcosiaTranslationActiveGlobe_isInAppBundle() {
        XCTAssertNotNil(UIImage(named: ImageIdentifiers.Translations.translationActiveEcosia))
    }

    // The globe is Grellow 500 in light appearance and Grellow 100 (`brandFeatured`) in dark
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

    // Renders the 24pt icon and reads a pixel on the globe's outer ring, where it meets the equator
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
}
// swiftlint:enable implicitly_unwrapped_optional
