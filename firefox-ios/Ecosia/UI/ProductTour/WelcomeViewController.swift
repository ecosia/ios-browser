// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import Common
import SwiftUI

@MainActor
public protocol WelcomeDelegate: AnyObject {
    func welcomeDidFinish(_ welcome: WelcomeViewController)
    func welcomeDidRequestSignIn(_ welcome: WelcomeViewController)
    /// Calls `completion` once feature flags are fetched, so the screen can show the right experiment group.
    func welcomeWaitForFeatureFlags(_ welcome: WelcomeViewController, completion: @escaping @MainActor () -> Void)
}

public final class WelcomeViewController: UIViewController {
    private weak var delegate: WelcomeDelegate?
    let windowUUID: WindowUUID
    private let featureFlagsTimeout: TimeInterval
    private var featureFlagsDeadline = Date.distantFuture
    private(set) var featureFlagsReady = false

    required init?(coder: NSCoder) { nil }

    public init(delegate: WelcomeDelegate, windowUUID: WindowUUID, featureFlagsTimeout: TimeInterval = 3) {
        self.delegate = delegate
        self.windowUUID = windowUUID
        self.featureFlagsTimeout = featureFlagsTimeout
        super.init(nibName: nil, bundle: nil)
        modalPresentationCapturesStatusBarAppearance = true
        definesPresentationContext = true
    }

    override public var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override public func viewDidLoad() {
        super.viewDidLoad()

        featureFlagsDeadline = Date().addingTimeInterval(featureFlagsTimeout)
        delegate?.welcomeWaitForFeatureFlags(self) { [weak self] in
            self?.featureFlagsReady = true
        }

        let swiftUIView = WelcomeView(
            windowUUID: windowUUID,
            waitUntilReady: { [weak self] in await self?.waitForFeatureFlags() },
            onFinish: { [weak self] in
                guard let self = self else { return }
                self.delegate?.welcomeDidFinish(self)
            },
            onSignIn: { [weak self] in
                guard let self = self else { return }
                self.delegate?.welcomeDidRequestSignIn(self)
            }
        )

        let hostingController = UIHostingController(rootView: swiftUIView)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(hostingController)
        view.addSubview(hostingController.view)
        hostingController.didMove(toParent: self)

        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: view.topAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    /// Lets a fresh install see its experiment group without holding the screen when flags are slow.
    func waitForFeatureFlags() async {
        while !featureFlagsReady, Date() < featureFlagsDeadline, !Task.isCancelled {
            try? await Task.sleep(duration: 0.1)
        }
    }
}
