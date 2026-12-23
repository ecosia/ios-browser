// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Redux
import Shared

@MainActor
final class EcosiaStartAtHomeMiddleware {
    private let windowManager: WindowManager
    private let logger: Logger
    private let dateProvider: DateProvider
    var ntpReturnHandler = NTPReturnAfterTimeAwayHandler()

    // Ecosia: No profile here: `ntpReturnHandler` resolves it lazily, only for Variant B. Resolving it at init
    // crashes when AppContainer is reset during unit-test setUp before this middleware is constructed.
    init(windowManager: WindowManager = (AppContainer.shared.resolveOptional() as WindowManager?) ?? WindowManagerImplementation(),
         logger: Logger = DefaultLogger.shared,
         dateProvider: DateProvider = SystemDateProvider()) {
        self.windowManager = windowManager
        self.logger = logger
        self.dateProvider = dateProvider
    }

    lazy var startAtHomeProvider: Middleware<AppState> = { state, action in
        switch action.actionType {
        case StartAtHomeActionType.didBrowserBecomeActive:
            store.dispatch(
                StartAtHomeAction(
                    shouldStartAtHome: self.ntpReturnHandler.returnToNTPIfNeeded(windowUUID: action.windowUUID,
                                                                                 now: self.dateProvider.now()),
                    windowUUID: action.windowUUID,
                    actionType: StartAtHomeMiddlewareActionType.startAtHomeCheckCompleted
                )
            )
        default: break
        }
    }
}
