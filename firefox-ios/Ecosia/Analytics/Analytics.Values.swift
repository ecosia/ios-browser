// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

extension Analytics {
    public enum Category: String {
        case
        account,
        activity,
        autocomplete = "autocomplete_suggestion",
        bookmarks,
        brazeIAM = "braze_iam",
        browser,
        external,
        intro,
        menu,
        menuStatus = "menu_status",
        migration,
        navigation,
        // Surface the AI-tools drawer was used on. The tracking plan also allows
        // `ai_search` and `index`; iOS only ever shows the drawer on the new-tab
        // page, so those two are intentionally absent. Distinct from `ntp`, which
        // the plan reserves for the older new-tab-page events.
        newTab = "new_tab",
        ntp,
        pushNotificationConsent = "push_notification_consent",
        settings
    }

    public enum Label: String {
        case
        analytics,
        accountNudgeCard = "account_nudge_card",
        clear,
        close,
        market,
        modeSelection = "mode_selection",
        fileUploadInitiated = "file_upload_initiated",
        fileUploadCompleted = "file_upload_completed",
        fileUploadFailed = "file_upload_failed",
        profile,
        signIn = "sign_in",
        signUp = "sign_up",
        toolbar

        public enum Bookmarks: String {
            case
            importFunctionality = "import_functionality",
            learnMore = "learn_more",
            `import`
        }

        public enum DefaultBrowser: String {
            case
            deeplink = "default_browser_deeplink",
            promo = "default_browser_promo",
            settings = "default_browser_settings",
            settingsNudgeCard = "default_browser_settings_nudge_card"
        }

        public enum Menu: String {
            case
            bookmarks,
            copyLink = "copy_link",
            customizeHomepage = "customize_homepage",
            downloads,
            findInPage = "find_in_page",
            help,
            history,
            home,
            newTab = "new_tab",
            openInSafari = "open_in_safari",
            readingList = "reading_list",
            reportIssue = "report_issue",
            requestDesktopSite = "request_desktop_site",
            settings,
            share,
            zoom
        }

        public enum MenuStatus: String {
            case
            bookmark,
            darkMode = "dark_mode",
            readingList = "reading_list",
            shortcut
        }

        public enum Migration: String {
            case
            tabs
        }

        public enum Navigation: String {
            case
            help,
            inapp,
            market,
            news,
            privacy,
            projects,
            sendFeedback = "send_feedback",
            terms
        }

        public enum NTP: String {
            case
            climateCounter = "climate_counter",
            customize,
            impact,
            news,
            quickActions = "quick_actions",
            returnAfterTimeAway = "return_after_time_away",
            topSites = "top_sites",
            history
        }

        /// Where the wallpaper picker was opened from.
        public enum WallpaperPicker: String {
            case
            customisationPanel = "customisation_panel",
            settings
        }

        public enum Onboarding: String {
            case
            welcome = "welcome_screen",
            firstSearchCard = "first_search_card",
            serpTour = "serp_tour",
            privacyTour = "privacy_tour"
        }

        public enum Settings: String {
            case
            aiOverviews = "ai_overviews",
            analytics,
            clear,
            searchProvider = "search_provider",
            toolbar,
            appIcon = "app_icon"
        }

        public enum AIChat: String {
            case
            cta = "ai_search_cta"
        }
    }

    public enum Action: String {
        case
        change,
        click,
        disable,
        dismiss,
        display,
        enable,
        error,
        open,
        receive,
        success,
        view,
        wallpaperChanged = "wallpaper_changed"

        public enum Activity: String {
            case
            launch,
            resume
        }

        public enum APNConsent: String {
            case
            allow,
            deny,
            error,
            view
        }

        public enum Bookmarks: String {
            case
            `import`
        }

        public enum BrazeIAM: String {
            case
            click,
            dismiss,
            view
        }

        public enum NewsletterCardExperiment: String {
            case
            click,
            dismiss,
            view
        }

        public enum NTPCustomization: String {
            case
            click,
            disable,
            enable
        }

        public enum Promo: String {
            case
            click,
            close,
            view
        }

        public enum SeedCounter: String {
            case
            level,
            collect,
            click
        }

        public enum TopSite: String {
            case
            click,
            openNewTab = "open_new_tab",
            openPrivateTab = "open_private_tab",
            pin,
            remove,
            unpin
		}

        public enum Welcome: String {
            case
            click,
            display
        }
    }

    public enum Property: String {
        case
        account,
        aiToolsMenu = "ai_tools_menu",
        cancel,
        defaultBrowserSet = "default_browser_set",
        defaultBrowserNotSet = "default_browser_not_set",
        enable,
        disable,
        header,
        home,
        detail,
        menu,
        nativeSettings = "native_settings",
        signOut = "sign_out"

        /// `action` field of the `mode_selection` payload: whether the user picked
        /// a chat mode or cleared the active one.
        public enum ChatModeAction: String {
            case
            select,
            deselect
        }

        /// `source` field of the `file_upload_initiated` payload. Native iOS
        /// only has picker selection — there is no drag-and-drop path.
        public enum FileUploadSource: String {
            case buttonClick = "button_click"
        }

        /// `error_type` field of the `file_upload_failed` payload.
        public enum FileUploadErrorType: String {
            case
            unsupportedFormat = "unsupported_format",
            tooLarge = "too_large",
            parseFailed = "parse_failed",
            timeout
        }

        public enum APNConsent: String {
            case
            home,
            onLaunchPrompt = "on_launch_prompt"
        }

        public enum Bookmarks: String {
            case
            `import`,
            export,
            emptyState = "empty_state",
            success,
            error
        }

        public enum Library: String {
            case
            bookmarks,
            downloads,
            history,
            readingList = "reading_list"
        }

        public enum ShareContent: String {
            case
            ntp,
            web,
            file
        }

        public enum SettingsPrivateDataSection: String {
            case
            websites = "websites_data",
            main = "all_private_data"
        }

        public enum ClimateCounter: String {
            case
            totalTrees = "total_trees",
            totalInvested = "total_invested"
        }

        public enum TopSite: String {
            case
            `default`,
            mostVisited = "most_visited",
            pinned
        }

        public enum Welcome: String {
            case
            signIn = "sign_in",
            maybeLater = "maybe_later",
            close,
            skipDialog = "skip_dialog",
            skipDialogSignIn = "skip_dialog_sign_in",
            skipDialogContinue = "skip_dialog_continue"
        }
    }
}
