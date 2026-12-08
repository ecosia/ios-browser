// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import XCTest

/// MOB-5373: dragging the search suggestions closes the keyboard, as on main. Firefox 155.1 switched the
/// suggestions table to `.none`.
@MainActor
final class SearchViewControllerKeyboardDismissTests: XCTestCase {
    // swiftlint:disable implicitly_unwrapped_optional
    private var profile: MockProfile!
    private var tabManager: MockTabManager!
    // swiftlint:enable implicitly_unwrapped_optional

    override func setUp() {
        super.setUp()
        tabManager = MockTabManager()
        DependencyHelperMock().bootstrapDependencies(injectedTabManager: tabManager)
        profile = makeProfile()
    }

    override func tearDown() {
        profile.shutdown()
        profile = nil
        tabManager = nil
        DependencyHelperMock().reset()
        super.tearDown()
    }

    func testSuggestionsTable_dismissesKeyboardOnDrag() throws {
        let browser = BrowserViewController(profile: profile, tabManager: tabManager)
        browser.createSearchControllerIfNeeded()
        let subject = try XCTUnwrap(browser.searchController)

        subject.loadViewIfNeeded()

        XCTAssertEqual(subject.tableView.keyboardDismissMode, .onDrag)
    }
}
