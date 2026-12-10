// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client
// swiftlint:disable implicitly_unwrapped_optional

@MainActor
final class EcosiaBrowserViewControllerLayoutManagerTests: XCTestCase {
    private var parentView: UIView!
    private var headerView: UIView!
    private var toolbarHelper: MockToolbarHelper!
    private var bottomContainer: BaseAlphaStackView!
    private var overKeyboardContainer: BaseAlphaStackView!
    private var bottomContentStackView: BaseAlphaStackView!
    private var navigationToolbarContainer: UIView!

    override func setUp() async throws {
        try await super.setUp()
        parentView = UIView(frame: CGRect(x: 0, y: 0, width: 375, height: 812))
        headerView = UIView()
        toolbarHelper = MockToolbarHelper()
        bottomContainer = BaseAlphaStackView()
        overKeyboardContainer = BaseAlphaStackView()
        bottomContentStackView = BaseAlphaStackView()
        navigationToolbarContainer = UIView()
    }

    override func tearDown() async throws {
        toolbarHelper = nil
        headerView = nil
        parentView = nil
        bottomContainer = nil
        overKeyboardContainer = nil
        bottomContentStackView = nil
        navigationToolbarContainer = nil
        try await super.tearDown()
    }

    // The bottom pin stays required when no keyboard constraint can override it
    func test_setupOverKeyboardContainerConstraints_withoutKeyboardAnchor_pinIsRequired() {
        let subject = createSubject()
        subject.setupBottomContainerConstraints()
        subject.setupOverKeyboardContainerConstraints()

        XCTAssertEqual(subject.overKeyboardContainerConstraint?.priority, .required)
    }

    // The bottom pin yields to the keyboard constraint when there is one
    func test_setupOverKeyboardContainerConstraints_withKeyboardAnchor_pinIsDefaultHigh() {
        let keyboardGuide = makeFakeKeyboardGuide()
        let subject = createSubject(keyboardTopAnchor: keyboardGuide.topAnchor)
        subject.setupBottomContainerConstraints()
        subject.setupOverKeyboardContainerConstraints()

        XCTAssertEqual(subject.overKeyboardContainerConstraint?.priority, .defaultHigh)
    }

    // MARK: - Helpers

    private func createSubject(keyboardTopAnchor: NSLayoutYAxisAnchor? = nil) -> BrowserViewControllerLayoutManager {
        let subviews: [UIView] = [headerView, bottomContainer, overKeyboardContainer,
                                  bottomContentStackView, navigationToolbarContainer]
        subviews.forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            parentView.addSubview($0)
        }
        let subject = BrowserViewControllerLayoutManager(parentView: parentView,
                                                         headerView: headerView,
                                                         bottomContainer: bottomContainer,
                                                         overKeyboardContainer: overKeyboardContainer,
                                                         bottomContentStackView: bottomContentStackView,
                                                         navigationToolbarContainer: navigationToolbarContainer,
                                                         toolbarHelper: toolbarHelper,
                                                         keyboardTopAnchor: keyboardTopAnchor)
        trackForMemoryLeaks(subject)
        return subject
    }

    /// A fully controllable keyboard guide, so the tests don't depend on a real system keyboard.
    private func makeFakeKeyboardGuide() -> UILayoutGuide {
        let guide = UILayoutGuide()
        parentView.addLayoutGuide(guide)
        NSLayoutConstraint.activate([
            guide.leadingAnchor.constraint(equalTo: parentView.leadingAnchor),
            guide.trailingAnchor.constraint(equalTo: parentView.trailingAnchor),
            guide.bottomAnchor.constraint(equalTo: parentView.bottomAnchor),
            guide.heightAnchor.constraint(equalToConstant: 0)
        ])
        return guide
    }
}
// swiftlint:enable implicitly_unwrapped_optional
