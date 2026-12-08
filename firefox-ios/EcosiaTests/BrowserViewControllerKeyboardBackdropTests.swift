// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import XCTest

/// MOB-5374: with the bottom search bar, an opaque backdrop sits behind the search controller so the page
/// doesn't show through the translucent bars while editing, as on main. Firefox 155.1 dropped it.
@MainActor
final class BrowserViewControllerKeyboardBackdropTests: XCTestCase {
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

    func testShowSearchController_withBottomSearchBar_addsThemedBackdropBelowOverKeyboard() throws {
        let subject = createSubject(isBottomSearchBar: true)

        subject.showSearchController()

        let backdrop = try XCTUnwrap(subject.keyboardBackdrop)
        XCTAssertTrue(backdrop.superview === subject.view)
        XCTAssertEqual(backdrop.backgroundColor, subject.currentTheme().colors.layer1)
        let subviews = subject.view.subviews
        let backdropIndex = try XCTUnwrap(subviews.firstIndex(of: backdrop))
        let overKeyboardIndex = try XCTUnwrap(subviews.firstIndex(of: subject.overKeyboardContainer))
        XCTAssertLessThan(backdropIndex, overKeyboardIndex)
    }

    func testShowSearchController_twice_keepsOneBackdrop() throws {
        let subject = createSubject(isBottomSearchBar: true)
        subject.showSearchController()
        let backdrop = try XCTUnwrap(subject.keyboardBackdrop)

        subject.showSearchController()

        XCTAssertTrue(subject.keyboardBackdrop === backdrop)
    }

    func testShowSearchController_withTopSearchBar_addsNoBackdrop() {
        let subject = createSubject(isBottomSearchBar: false)

        subject.showSearchController()

        XCTAssertNil(subject.keyboardBackdrop)
    }

    func testHideSearchController_removesBackdrop() throws {
        let subject = createSubject(isBottomSearchBar: true)
        subject.showSearchController()
        let backdrop = try XCTUnwrap(subject.keyboardBackdrop)

        subject.hideSearchController()

        XCTAssertNil(subject.keyboardBackdrop)
        XCTAssertNil(backdrop.superview)
    }

    func testSearchBarMovesToTop_whileEditing_removesBackdrop() throws {
        let subject = createSubject(isBottomSearchBar: true)
        subject.showSearchController()
        let backdrop = try XCTUnwrap(subject.keyboardBackdrop)

        subject.searchBarPositionDidChange(newSearchBarPosition: .top)

        XCTAssertNil(subject.keyboardBackdrop)
        XCTAssertNil(backdrop.superview)
    }

    func testSearchBarMovesToBottom_whileEditing_addsBackdrop() {
        let subject = createSubject(isBottomSearchBar: false)
        subject.showSearchController()
        XCTAssertNil(subject.keyboardBackdrop)

        subject.searchBarPositionDidChange(newSearchBarPosition: .bottom)

        XCTAssertNotNil(subject.keyboardBackdrop?.superview)
    }

    func testSearchBarMovesToBottom_notEditing_addsNoBackdrop() {
        let subject = createSubject(isBottomSearchBar: false)

        subject.searchBarPositionDidChange(newSearchBarPosition: .bottom)

        XCTAssertNil(subject.keyboardBackdrop)
    }

    private func createSubject(isBottomSearchBar: Bool) -> BrowserViewController {
        // A mock centre keeps the BVC's own search bar position post from reaching handlers after tearDown
        let subject = BrowserViewController(profile: profile,
                                            tabManager: tabManager,
                                            notificationCenter: MockNotificationCenter())
        subject.isBottomSearchBar = isBottomSearchBar
        subject.view.frame = CGRect(x: 0, y: 0, width: 375, height: 812)
        subject.loadViewIfNeeded()
        // A BVC that outlives its test keeps observing AI-free searching and crashes later tests
        addTeardownBlock { [weak subject] in
            XCTAssertNil(subject, "BrowserViewController should be released after the test")
        }
        addTeardownBlock { [weak subject] in
            subject?.searchController?.searchDelegate = nil
            subject?.destroySearchController()
        }
        return subject
    }
}
