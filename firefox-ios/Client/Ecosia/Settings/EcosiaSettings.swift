// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit
import Shared
import Ecosia

// Ecosia: Optional default so NTP customization and other Ecosia settings can call reloadHomepage().
extension SettingsDelegate {
    func reloadHomepage() {}
}

func ecosiaDisclosureIndicator(theme: Theme) -> UIImageView {
    let config = UIImage.SymbolConfiguration(pointSize: 16)
    let disclosureIndicator = UIImageView(image: .init(systemName: "chevron.right", withConfiguration: config))
    disclosureIndicator.contentMode = .center
    disclosureIndicator.tintColor = theme.colors.ecosia.textSecondary
    disclosureIndicator.sizeToFit()
    return disclosureIndicator
}

/// Hidden placeholder used by the nudge card section.
/// Carries the accessibility identifier so `isDefaultBrowserCell` can identify the section,
/// but `hidden = true` ensures no row is rendered.
final class EcosiaDefaultBrowserNudgeCardPlaceholder: Setting {
    override var hidden: Bool { true }
    override var accessibilityIdentifier: String? {
        AccessibilityIdentifiers.Settings.DefaultBrowser.defaultBrowser
    }
}

final class EcosiaDefaultBrowserSettings: Setting {
    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.defaultBrowser }

    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return ecosiaDisclosureIndicator(theme: theme)
    }

    override var title: NSAttributedString? {
        NSAttributedString(string: .localized(.defaultBrowserSettingTitle), attributes: [:])
    }

    override func onClick(_ navigationController: UINavigationController?) {
        guard let theme else { return }
        DefaultBrowserCoordinator.makeDefaultCoordinatorAndShowDetailViewFrom(navigationController,
                                                                              analyticsLabel: .settings,
                                                                              topViewContentBackground: EcosiaColor.DarkGreen50.color,
                                                                              with: theme)
    }
}

final class SearchAreaSetting: Setting {
    override var hidden: Bool {
        !SearchProviderSelection.showsEcosiaSearchSettings
    }

    override var title: NSAttributedString? {
        NSAttributedString(string: .localized(.searchRegion), attributes: [:])
    }

    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return ecosiaDisclosureIndicator(theme: theme)
    }

    override var style: UITableViewCell.CellStyle { return .value1 }

    override var status: NSAttributedString { return NSAttributedString(string: Markets.current ?? "") }

    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.searchRegion }

    let windowUUID: UUID
    init(settings: SettingsTableViewController) {
        self.windowUUID = settings.windowUUID
        super.init()
    }

    override func onClick(_ navigationController: UINavigationController?) {
        navigationController?.pushViewController(MarketsController(style: .insetGrouped, windowUUID: windowUUID), animated: true)
    }

    override func onConfigureCell(_ cell: UITableViewCell, theme: Theme) {
        super.onConfigureCell(cell, theme: theme)
        cell.detailTextLabel?.numberOfLines = 2
        cell.detailTextLabel?.adjustsFontSizeToFitWidth = true
        cell.detailTextLabel?.minimumScaleFactor = 0.8
        cell.detailTextLabel?.allowsDefaultTighteningForTruncation = true
        cell.textLabel?.numberOfLines = 2
    }
}

final class SafeSearchSettings: Setting {
    override var hidden: Bool {
        !SearchProviderSelection.showsEcosiaSearchSettings
    }

    override var title: NSAttributedString? {
        NSAttributedString(string: .localized(.safeSearch), attributes: [:])
    }

    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return ecosiaDisclosureIndicator(theme: theme)
    }

    override var style: UITableViewCell.CellStyle { return .value1 }

    override var status: NSAttributedString { return NSAttributedString(string: FilterController.current ?? "") }

    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.safeSearch }

    let windowUUID: UUID
    init(settings: SettingsTableViewController) {
        self.windowUUID = settings.windowUUID
        super.init()
    }

    override func onClick(_ navigationController: UINavigationController?) {
        navigationController?.pushViewController(FilterController(style: .insetGrouped, windowUUID: windowUUID), animated: true)
    }

    override func onConfigureCell(_ cell: UITableViewCell, theme: Theme) {
        super.onConfigureCell(cell, theme: theme)
        cell.detailTextLabel?.numberOfLines = 2
        cell.textLabel?.numberOfLines = 2
    }
}

final class AutoCompleteSettings: BoolSetting {
    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.autoComplete }

    override var hidden: Bool {
        !SearchProviderSelection.showsEcosiaSearchSettings
    }

    convenience init(prefs: Prefs, theme: Theme) {
        self.init(prefs: prefs,
                  theme: theme,
                  prefKey: "",
                  defaultValue: true,
                  titleText: .localized(.autocomplete),
                  statusText: .localized(.shownUnderSearchField),
                  settingDidChange: { value in
            User.shared.autoComplete = value
        })
    }

    override func displayBool(_ control: UISwitch) {
        control.isOn = User.shared.autoComplete
    }

    override func writeBool(_ control: UISwitch) {
        User.shared.autoComplete = control.isOn
    }
}

final class AIOverviewsSearchSettings: BoolSetting {
    override var hidden: Bool {
        !SearchProviderSelection.showsEcosiaSearchSettings
    }

    override var enabled: Bool {
        get { !AIFreeSearchingSelection.isActive }
        // swiftlint:disable unused_setter_value
        set { }
        // swiftlint:enable unused_setter_value
    }

    override var accessibilityIdentifier: String? {
        EcosiaAccessibilityIdentifiers.Settings.aiOverviewsSwitch
    }

    convenience init(prefs: Prefs, theme: Theme) {
        self.init(prefs: prefs,
                  theme: theme,
                  prefKey: EcosiaAccessibilityIdentifiers.Settings.aiOverviewsSwitch,
                  defaultValue: false,
                  titleText: .localized(.aiOverviewsTitle),
                  statusText: .localized(.aiOverviewsDescription),
                  settingDidChange: { value in
            User.shared.aiOverviews = value
            Analytics.shared.toggleAIChatOverviewsSetting(enabled: value)
        })
    }

    override func displayBool(_ control: UISwitch) {
        control.isOn = User.shared.aiOverviews
    }

    override func writeBool(_ control: UISwitch) {
        User.shared.aiOverviews = control.isOn
    }
}

final class AIFreeSearchingSearchSettings: BoolSetting {
    override var hidden: Bool {
        !AIFreeSearchingSelection.isAvailable
    }

    override var accessibilityIdentifier: String? {
        EcosiaAccessibilityIdentifiers.Settings.aiFreeSearchingSwitch
    }

    convenience init(prefs: Prefs, theme: Theme, settings: SettingsTableViewController) {
        self.init(prefs: prefs,
                  theme: theme,
                  prefKey: EcosiaAccessibilityIdentifiers.Settings.aiFreeSearchingSwitch,
                  defaultValue: false,
                  titleText: .localized(.aiFreeSearchingTitle),
                  settingDidChange: { [weak settings] value in
            // Each browser window switches page summaries and translations, as it does when
            // AI-free searching changes on the web.
            AIFreeSearchingSelection.setEnabled(value)
            guard let settings else { return }
            // The Page Summaries and Translation rows under the toggle show their new values.
            settings.settings = settings.generateSettings()
            settings.tableView.reloadData()
        })
    }

    override func displayBool(_ control: UISwitch) {
        control.isOn = User.shared.aiFreeSearching == true
    }

    override func writeBool(_ control: UISwitch) {
        AIFreeSearchingSelection.setEnabled(control.isOn)
    }
}

final class EcosiaPrivacyPolicySetting: Setting {
    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.privacyPolicy }

    override var title: NSAttributedString? {
        return NSAttributedString(string: .localized(.privacy), attributes: [:])
    }

    override var url: URL? {
        return EcosiaEnvironment.current.urlProvider.privacy
    }

    let windowUUID: UUID
    init(settings: SettingsTableViewController) {
        self.windowUUID = settings.windowUUID
        super.init()
    }

    override func onClick(_ navigationController: UINavigationController?) {
        setUpAndPushSettingsContentViewController(navigationController, url: self.url, windowUUID: windowUUID)
        Analytics.shared.navigation(.open, label: .privacy)
    }
}

final class EcosiaTermsSetting: Setting {
    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.terms }

    override var title: NSAttributedString? {
        return NSAttributedString(string: .localized(.terms), attributes: [:])
    }

    override var url: URL? {
        return EcosiaEnvironment.current.urlProvider.terms
    }

    let windowUUID: UUID
    init(settings: SettingsTableViewController) {
        self.windowUUID = settings.windowUUID
        super.init()
    }

    override func onClick(_ navigationController: UINavigationController?) {
        setUpAndPushSettingsContentViewController(navigationController, url: self.url, windowUUID: windowUUID)
        Analytics.shared.navigation(.open, label: .terms)
    }
}

final class EcosiaSendAnonymousUsageDataSetting: BoolSetting {
    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.sendAnonymousUsageData }

    convenience init(prefs: Prefs, theme: Theme) {
        self.init(prefs: prefs,
                  theme: theme,
                  prefKey: "",
                  defaultValue: true,
                  titleText: .localized(.sendUsageDataSettingsTitle),
                  statusText: .localized(.sendUsageDataSettingsDescription),
                  settingDidChange: { value in
            User.shared.sendAnonymousUsageData = value
            Analytics.shared.sendAnonymousUsageDataSetting(enabled: value)
        })
    }

    override func displayBool(_ control: UISwitch) {
        control.isOn = User.shared.sendAnonymousUsageData
    }

    override func writeBool(_ control: UISwitch) {
        User.shared.sendAnonymousUsageData = control.isOn
    }
}

final class HomepageSettings: Setting {
    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.homepage }

    private var profile: Profile?
    private weak var settings: SettingsTableViewController?

    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return ecosiaDisclosureIndicator(theme: theme)
    }

    let windowUUID: WindowUUID
    init(settings: SettingsTableViewController, settingsDelegate: SettingsDelegate?) {
        self.profile = settings.profile
        self.settings = settings
        self.windowUUID = settings.windowUUID
        super.init(title: NSAttributedString(string: .localized(.homepage)))
        self.delegate = settingsDelegate
    }

    override func onClick(_ navigationController: UINavigationController?) {
        guard let profile, let tabManager = settings?.tabManager else { return }
        let viewController = HomePageSettingViewController(
            prefs: profile.prefs,
            settingsDelegate: delegate,
            tabManager: tabManager
        )
        viewController.profile = profile
        navigationController?.pushViewController(viewController, animated: true)
    }
}

final class WallpaperSetting: Setting {
    private weak var settings: SettingsTableViewController?
    private let showsIcon: Bool
    let analyticsLabel: Analytics.Label.WallpaperPicker

    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return ecosiaDisclosureIndicator(theme: theme)
    }

    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.wallpaper }

    override var status: NSAttributedString? {
        NSAttributedString(string: .localized(.wallpaperSettingSubtitle))
    }

    init(settings: SettingsTableViewController,
         analyticsLabel: Analytics.Label.WallpaperPicker,
         showsIcon: Bool = false) {
        self.settings = settings
        self.analyticsLabel = analyticsLabel
        self.showsIcon = showsIcon
        super.init(title: NSAttributedString(string: .localized(.wallpaper)))
    }

    override func onConfigureCell(_ cell: UITableViewCell, theme: Theme) {
        super.onConfigureCell(cell, theme: theme)
        // The base Setting has no public way to set its image, so the icon is applied to the cell directly.
        guard showsIcon else { return }
        cell.imageView?.image = UIImage(named: "wallpaperSetting")
    }

    override func onClick(_ navigationController: UINavigationController?) {
        guard let settings else { return }
        WallpaperPickerSheet.present(from: settings, windowUUID: settings.windowUUID, analyticsLabel: analyticsLabel)
    }
}

/// Setting option that opens the Ecosia Help Center
@MainActor
class HelpCenterSetting: Setting {
    override var accessoryType: UITableViewCell.AccessoryType { return .disclosureIndicator }

    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.helpCenter }

    override var url: URL? {
        return EcosiaEnvironment.current.urlProvider.faq
    }

    let windowUUID = WindowUUID()

    override func onClick(_ navigationController: UINavigationController?) {
        setUpAndPushSettingsContentViewController(navigationController, url: self.url, windowUUID: windowUUID)
        Analytics.shared.navigation(.open, label: .help)
    }

    init() {
        super.init(title: NSAttributedString(string: String.localized(.helpCenter)))
    }
}

/// Setting for displaying the feedback view from the settings menu
@MainActor
class EcosiaSendFeedbackSetting: Setting {
    override var accessoryType: UITableViewCell.AccessoryType { return .disclosureIndicator }

    override var accessibilityIdentifier: String? { EcosiaAccessibilityIdentifiers.Settings.sendFeedback }

    let windowUUID: WindowUUID

    override func onClick(_ navigationController: UINavigationController?) {
        let feedbackVC = FeedbackViewController(windowUUID: windowUUID)
        feedbackVC.onFeedbackSubmitted = { [weak self, weak navigationController] in
            self?.showThankYouToast(in: navigationController?.view)
        }
        navigationController?.present(feedbackVC, animated: true)
        Analytics.shared.navigation(.open, label: .sendFeedback)
    }

    /// Show a toast thanking the user for their feedback
    private func showThankYouToast(in view: UIView?) {
        guard let view,
              let themeManager: ThemeManager = AppContainer.shared.resolve() else {
            return
        }

        // Get the default theme
        let theme = themeManager.getCurrentTheme(for: windowUUID)

        // Show the thank you message
        SimpleToast().ecosiaShowAlertWithText(
            String.localized(.thankYouForYourFeedback),
            bottomContainer: view,
            theme: theme,
            bottomInset: view.layoutMargins.bottom)
    }

    init(settings: SettingsTableViewController) {
        self.windowUUID = settings.windowUUID
        super.init(title: NSAttributedString(string: String.localized(.sendFeedback)))
    }

    init() {
        self.windowUUID = WindowUUID()
        super.init(title: NSAttributedString(string: String.localized(.sendFeedback)))
    }
}

extension Setting {
    // Helper method to set up and push a SettingsContentViewController
    func setUpAndPushSettingsContentViewController(_ navigationController: UINavigationController?,
                                                   url: URL? = nil,
                                                   windowUUID: WindowUUID) {
        if let url = self.url {
            let viewController = SettingsContentViewController(windowUUID: windowUUID)
            viewController.settingsTitle = self.title
            viewController.url = url
            navigationController?.pushViewController(viewController, animated: true)
        }
    }
}
