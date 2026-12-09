// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

@MainActor
final class EcosiaSolidWallpaperTests: XCTestCase {

    func test_ID_isNotFirefoxsDefault() {
        XCTAssertNotEqual(EcosiaSolidWallpaper.wallpaper.id, Wallpaper.baseWallpaper.id)
    }

    func test_image_usesTheThemesDecorativeBackgroundInLightAndDarkMode() {
        let image = EcosiaSolidWallpaper.image

        let light = image.imageAsset?.image(with: UITraitCollection(userInterfaceStyle: .light))
        let dark = image.imageAsset?.image(with: UITraitCollection(userInterfaceStyle: .dark))

        XCTAssertEqual(pixelColor(of: light), pixelColor(of: EcosiaLightTheme().colors.ecosia.backgroundPrimaryDecorative))
        XCTAssertEqual(pixelColor(of: dark), pixelColor(of: EcosiaDarkTheme().colors.ecosia.backgroundPrimaryDecorative))
        XCTAssertNotEqual(pixelColor(of: light), pixelColor(of: dark))
    }

    func test_solidConfiguration_showsTheColourWithThePlainBackgroundStyle() {
        let configuration = EcosiaHomepageAdapter.solidConfiguration

        XCTAssertEqual(configuration.id, EcosiaSolidWallpaper.ID)
        XCTAssertNotNil(configuration.portraitImage)
        XCTAssertNotNil(configuration.landscapeImage)
        XCTAssertFalse(configuration.hasImage)
    }

    private func pixelColor(of color: UIColor) -> [UInt8]? {
        pixelColor(of: UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        })
    }

    private func pixelColor(of image: UIImage?) -> [UInt8]? {
        guard let cgImage = image?.cgImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel,
                                width: 1,
                                height: 1,
                                bitsPerComponent: 8,
                                bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return pixel
    }
}
