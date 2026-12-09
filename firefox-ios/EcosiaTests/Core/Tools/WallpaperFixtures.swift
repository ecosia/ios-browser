// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import XCTest
@testable import Ecosia

enum WallpaperFixtures {
    static let manifestURL = URL(string: "https://cdn.example.org/wallpapers/v1/ios.v1.json")!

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

    static var imageData: Data {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).pngData { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }

    static func url(_ path: String) -> URL {
        URL(string: path, relativeTo: manifestURL)!.absoluteURL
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
