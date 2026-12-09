// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import XCTest

/// MOB-5398 and MOB-5402: library panel layout that Firefox 162.0 changed from main.
@MainActor
final class LibraryPanelLayoutTests: XCTestCase {
    override func setUp() {
        super.setUp()
        DependencyHelperMock().bootstrapDependencies()
    }

    override func tearDown() {
        DependencyHelperMock().reset()
        super.tearDown()
    }

    func testSetNavigationBarHidden_liftsPanelToTopOfSafeArea() throws {
        let subject = makeLibraryViewController()
        let container = try XCTUnwrap(subject.view.subviews.first(where: { !($0 is UISegmentedControl) }))

        subject.setNavigationBarHidden(true)

        XCTAssertEqual(container.frame.minY, subject.view.safeAreaLayoutGuide.layoutFrame.minY, accuracy: 0.5)
    }

    func testSetNavigationBarHidden_false_restoresPanelBelowSegmentControl() throws {
        let subject = makeLibraryViewController()
        let container = try XCTUnwrap(subject.view.subviews.first(where: { !($0 is UISegmentedControl) }))
        let originalMinY = container.frame.minY

        subject.setNavigationBarHidden(true)
        subject.setNavigationBarHidden(false)

        XCTAssertEqual(container.transform, CGAffineTransform.identity)
        XCTAssertEqual(container.frame.minY, originalMinY, accuracy: 0.5)
    }

    private func makeLibraryViewController() -> LibraryViewController {
        let subject = LibraryViewController(profile: makeProfile(), tabManager: MockTabManager())
        // The coordinator normally sets one navigation controller per panel; the controller indexes into them
        subject.childPanelControllers = LibraryPanelType.allCases.map { _ in UINavigationController() }
        subject.view.frame = CGRect(x: 0, y: 0, width: 375, height: 762)
        subject.loadViewIfNeeded()
        // The segment control and the container's top constraint are added on appearance
        subject.viewWillAppear(false)
        subject.view.layoutIfNeeded()
        return subject
    }

    func testDownloadsEmptyState_labelSitsDirectlyUnderIcon() throws {
        let subject = DownloadsPanel(windowUUID: .XCTestDefaultUUID)
        subject.view.frame = CGRect(x: 0, y: 0, width: 375, height: 700)
        subject.loadViewIfNeeded()
        subject.view.layoutIfNeeded()
        let label = try XCTUnwrap(
            subject.view.allSubviews(ofType: UILabel.self)
                .first(where: { $0.text == .TabsTray.DownloadsPanel.EmptyStateTitle })
        )
        let icon = try XCTUnwrap(label.superview?.subviews.first(where: { $0 is UIImageView }))
        let fittingHeight = label.sizeThatFits(CGSize(width: label.bounds.width,
                                                      height: .greatestFiniteMagnitude)).height

        // A tie between the label's hugging and its low-priority bottom pin lets layout stretch the label
        let bottomPin = try XCTUnwrap(label.superview?.constraints.first(where: {
            $0.firstItem === label && $0.firstAttribute == .bottom && $0.relation == .equal
        }))

        XCTAssertGreaterThan(label.contentHuggingPriority(for: .vertical), bottomPin.priority)
        XCTAssertEqual(label.frame.height, fittingHeight, accuracy: 1)
        XCTAssertEqual(label.frame.minY - icon.frame.maxY, 15, accuracy: 0.5)
    }
}

private extension UIView {
    func allSubviews<T: UIView>(ofType type: T.Type) -> [T] {
        subviews.flatMap { ($0 as? T).map { [$0] } ?? [] } + subviews.flatMap { $0.allSubviews(ofType: type) }
    }
}
