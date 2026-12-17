// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// Accessibility identifiers for Ecosia-specific UI elements
public enum EcosiaAccessibilityIdentifiers {
    public static let bannerLogo = "ecosia_logo"

    public enum Account {
        public static let navButton = "account_nav_button"
        public static let seedCountView = "seed_count_view"
        public static let userAvatar = "user_avatar"
        public static let defaultAvatar = "default_avatar"
    }

    public enum NTP {
        public static let rotatingTitle = "ntp_rotating_title"
        public static let customizeButton = "ntp_customize_button"
        /// The homepage's search bar, which takes the address bar's place on the homepage.
        public static let searchBarTextField = "NTPSearchBarTextField"
        public static let searchBarSubmitButton = "NTPSearchBarSubmitButton"

        public enum ClimateImpact {
            public static let totalTreesCount = "total_trees_count"
            public static let totalInvestedCount = "total_invested_count"
            public static let totalTreesImage = "total_trees_image"
            public static let totalInvestedImage = "total_invested_image"
        }
    }

    public enum TabToolbar {
        public static let circleButton = "TabToolbar.circleButton"
    }

    public enum FindInPage {
        public static let searchField = "FindInPage.searchField"
        public static let matchCount = "FindInPage.matchCount"
        public static let findPrevious = "FindInPage.find_previous"
        public static let findNext = "FindInPage.find_next"
        public static let findClose = "FindInPage.close"
    }

    public enum Search {
        public static let suggestionCellPrefix = "searchSuggestion"
        public static let aiChatSuggestion = "searchSuggestion_aiChat"
    }

    public enum Settings {
        public static let defaultSearchEngine = "Settings.Search.defaultSearchEngine"
        public static let aiOverviewsSwitch = "Settings.aiOverviews.switch"
        public static let aiFreeSearchingSwitch = "Settings.aiFreeSearching.switch"
        public static let defaultBrowser = "Settings.Search.defaultBrowser"
        public static let searchRegion = "Settings.Search.region"
        public static let safeSearch = "Settings.Search.safeSearch"
        public static let autoComplete = "Settings.Search.autoComplete"
        public static let homepage = "Settings.Customization.homepage"
        public static let wallpaper = "Settings.Customization.wallpaper"
        public static let sendAnonymousUsageData = "Settings.Privacy.sendAnonymousUsageData"
        public static let privacyPolicy = "Settings.Privacy.privacyPolicy"
        public static let terms = "Settings.Privacy.terms"
        public static let helpCenter = "HelpCenter"
        public static let sendFeedback = "SendFeedback"
    }

    public enum Welcome {
        public static let title = "Welcome.title"
        public static let signInButton = "Welcome.signInButton"
        public static let maybeLaterButton = "Welcome.maybeLaterButton"
    }

    public enum SearchEnginePicker {
        private static let prefix = "SearchEnginePicker"

        public static func engine(_ engineID: String) -> String {
            "\(prefix).\(engineID)"
        }
    }

    public enum Debug {
        public static let customSearchProviderUnleash = "Debug.Unleash.customSearchProvider"
    }

    public enum AddressBar {
        public static let clearButton = "AddressBar.clearButton"
    }

    public enum OmniboxUpload {
        public static let signInSheetTitle = "omnibox_upload_sign_in_sheet_title"
        public static let signInSheetBody = "omnibox_upload_sign_in_sheet_body"
        public static let signInButton = "omnibox_upload_sign_in_button"
        public static let createAccountButton = "omnibox_upload_create_account_button"

        /// Attachment previews above the omnibox text field. Every id below except
        /// `attachmentsStrip` repeats once per attachment, so a query matches as many
        /// elements as there are tiles rather than exactly one.
        public static let attachmentsStrip = "omnibox_upload_attachments_strip"
        public static let attachmentTile = "omnibox_upload_attachment_tile"
        /// Present only while that tile is still uploading — absence means the upload settled.
        public static let attachmentSpinner = "omnibox_upload_attachment_spinner"
        public static let attachmentFileName = "omnibox_upload_attachment_file_name"
        public static let attachmentFileSize = "omnibox_upload_attachment_file_size"
        public static let attachmentImage = "omnibox_upload_attachment_image"
        public static let attachmentRemoveButton = "omnibox_upload_attachment_remove_button"

        /// Drawer shown when a third-party provider is selected. Upload happens on the
        /// provider's own site, so these mark the explainer rather than a picker.
        public static let providerRedirectTitle = "omnibox_upload_provider_redirect_title"
        public static let providerRedirectBody = "omnibox_upload_provider_redirect_body"
        public static let providerRedirectGoButton = "omnibox_upload_provider_redirect_go_button"
        public static let providerRedirectBackButton = "omnibox_upload_provider_redirect_back_button"
    }

    public enum ErrorView {
        public static let image = "error_view_image"
        public static let closeButton = "error_view_close_button"
    }

    /// Wallet-style stacked error toasts (`EcosiaErrorToastStack`). The collapsed and
    /// expanded layouts both exist in the view tree at all times; only the active one
    /// stays in the accessibility tree, so the presence of `expandedStack` is what
    /// distinguishes an expanded stack from a collapsed one.
    public enum ErrorToast {
        public static let container = "ecosia_error_toast_container"
        public static let collapsedStack = "ecosia_error_toast_collapsed_stack"
        public static let expandedStack = "ecosia_error_toast_expanded_stack"
        public static let card = "ecosia_error_toast_card"
    }
}
