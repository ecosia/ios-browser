// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// The manifest's `available` dates, both inclusive, compared with the device's local date.
public struct WallpaperAvailability: Decodable, Equatable, Sendable {
    public let from: WallpaperDay?
    public let until: WallpaperDay?

    public init(from: WallpaperDay? = nil, until: WallpaperDay? = nil) {
        self.from = from
        self.until = until
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        from = try container.decodeIfPresent(String.self, forKey: .from).map(Self.day)
        until = try container.decodeIfPresent(String.self, forKey: .until).map(Self.day)

        if let from, let until {
            // A range that ends before it starts is invalid, so the item is skipped rather than kept but never shown.
            guard from <= until else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "`from` is after `until`"))
            }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case from, until
    }

    private static func day(_ string: String) throws -> WallpaperDay {
        guard let day = WallpaperDay(string) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Not a YYYY-MM-DD date: \(string)"))
        }
        return day
    }

    public func includes(_ date: Date, timeZone: TimeZone = .current) -> Bool {
        let today = WallpaperDay(date, timeZone: timeZone)

        if let from {
            guard from <= today else { return false }
        }
        if let until {
            guard today <= until else { return false }
        }
        return true
    }
}

/// A `YYYY-MM-DD` calendar day.
public struct WallpaperDay: Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init?(_ string: String) {
        let formatter = DateFormatter.utcDay()
        guard let date = formatter.date(from: string) else { return nil }
        // Round-tripping rejects impossible dates such as `2026-02-30` and loose formats such as `2026-12-8`.
        guard formatter.string(from: date) == string else { return nil }
        // Read the day back in the formatter's own time zone, so the device's zone can't shift it.
        self.init(date, timeZone: formatter.timeZone)
    }

    public init(_ date: Date, timeZone: TimeZone) {
        // A fixed Gregorian calendar, so a non-Gregorian device calendar can't shift the day.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }

    public static func < (lhs: WallpaperDay, rhs: WallpaperDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}
