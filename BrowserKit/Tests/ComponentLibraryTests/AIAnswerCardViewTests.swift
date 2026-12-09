// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import XCTest
@testable import ComponentLibrary

// Ecosia: The answer card's header is solid text, like Ecosia's other AI labels
@MainActor
final class AIAnswerCardViewTests: XCTestCase {
    func test_applyTheme_headerUsesPrimaryTextColor() throws {
        for theme in [LightTheme(), DarkTheme()] as [Theme] {
            let subject = AIAnswerCardView(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
            subject.configure(header: "Summarised", body: "Body")
            subject.layoutIfNeeded()

            subject.applyTheme(theme: theme)

            let header = try XCTUnwrap(subject.subviews.compactMap { $0 as? UILabel }.first { $0.text == "Summarised" })
            XCTAssertEqual(header.textColor, theme.colors.textPrimary)
            let icon = try XCTUnwrap(subject.subviews.compactMap { $0 as? UIImageView }.first)
            XCTAssertEqual(icon.tintColor, theme.colors.textPrimary)
        }
    }
}
