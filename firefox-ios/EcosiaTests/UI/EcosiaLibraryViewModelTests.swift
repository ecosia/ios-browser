// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import Common
import Ecosia
@testable import Client
// swiftlint:disable implicitly_unwrapped_optional

@MainActor
final class EcosiaLibraryViewModelTests: XCTestCase {
    private var profile: MockProfile!

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()
        profile = makeProfile()
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        profile = nil
        try await super.tearDown()
    }

    // The history segment shows the Ecosia history icon, tinted with the segmented control
    func testSegmentedControlItems_historyUsesEcosiaIcon() throws {
        let subject = LibraryViewModel(withProfile: profile)

        let historyItem = subject.segmentedControlItems[1]
        let ecosiaHistory = try XCTUnwrap(UIImage.ecosia(named: "history"))

        XCTAssertEqual(historyItem.pngData(), ecosiaHistory.pngData())
        XCTAssertEqual(historyItem.renderingMode, .alwaysTemplate)
    }
}
// swiftlint:enable implicitly_unwrapped_optional
