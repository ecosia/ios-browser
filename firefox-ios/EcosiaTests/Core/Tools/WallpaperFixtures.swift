// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import XCTest
@testable import Ecosia

enum WallpaperFixtures {
    static let cdnFolder = "https://cdn.example.org/wallpapers/v1/"
    static let manifestURL = url(WallpaperManifest.FileName)

    static var mockManifestData: Data {
        get throws {
            let url = try XCTUnwrap(Bundle.ecosiaTests.url(forResource: "wallpapers-mock", withExtension: "json"))
            return try Data(contentsOf: url)
        }
    }

    static var mockManifest: WallpaperManifest {
        get throws {
            try JSONDecoder().decode(WallpaperManifest.self, from: mockManifestData)
        }
    }

    /// The mock manifest with every occurrence of `old` replaced, e.g. to bump an image version.
    static func mockManifestData(replacing old: String, with new: String) throws -> Data {
        let text = try XCTUnwrap(String(data: mockManifestData, encoding: .utf8))
        return Data(text.replacingOccurrences(of: old, with: new).utf8)
    }

    /// In-memory image bytes for the mock session to serve; nothing is written to disk.
    static var imageData: Data {
        pngData(width: 1, height: 1)
    }

    /// A different size from `imageData`, so a test can tell the landscape download from the portrait one.
    static var landscapeImageData: Data {
        pngData(width: 2, height: 1)
    }

    private static func pngData(width: CGFloat, height: CGFloat) -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: height)).pngData { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    static func url(_ path: String) -> URL {
        URL(string: cdnFolder + path)!
    }

    static func day(_ string: String) -> WallpaperDay {
        WallpaperDay(string)!
    }

    /// `day` at `time` in the given time zone.
    static func date(_ day: String = "2026-12-08", at time: String = "12:00", timeZone: TimeZone = .current) -> Date {
        let formatter = DateFormatter.utcDay()
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: "\(day) \(time)")!
    }
}
