// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia
import SwiftUI
import UIKit

/// Presents the wallpaper picker as a native bottom sheet; shared by every entry point.
@MainActor
enum WallpaperPickerSheet {
    static func present(from presenter: UIViewController,
                        windowUUID: WindowUUID,
                        analyticsLabel: Analytics.Label.WallpaperPicker) {
        let controller = UIHostingController<WallpaperPickerView?>(rootView: nil)
        controller.rootView = WallpaperPickerView(
            viewModel: WallpaperPickerViewModel(windowUUID: windowUUID, analyticsLabel: analyticsLabel),
            onClose: { [weak controller] in controller?.dismiss(animated: true) }
        )
        controller.modalPresentationStyle = .pageSheet
        if let sheet = controller.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        presenter.present(controller, animated: true)
    }
}
