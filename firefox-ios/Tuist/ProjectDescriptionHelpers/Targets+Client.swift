import ProjectDescription

/// Client app target and its settings.
public enum ClientTarget {
    private static let clientConfigurations: [Configuration] = [
        .debug(name: "Debug", settings: [
            "PROVISIONING_PROFILE_SPECIFIER": "match Development com.ecosia.ecosiaapp",
        ], xcconfig: "Client/Ecosia/BuildSettingsConfigurations/EcosiaDebug.xcconfig"),
        .debug(name: "BetaDebug", settings: [
            "PROVISIONING_PROFILE_SPECIFIER": "match Development com.ecosia.ecosiaapp.firefox",
        ], xcconfig: "Client/Ecosia/BuildSettingsConfigurations/EcosiaBetaDebug.xcconfig"),
        .debug(name: "Testing", settings: [
            "PROVISIONING_PROFILE_SPECIFIER": "match Development com.ecosia.ecosiaapp.firefox",
        ], xcconfig: "Client/Ecosia/BuildSettingsConfigurations/EcosiaTesting.xcconfig"),
        .release(name: "Release", settings: [
            "CODE_SIGN_IDENTITY": "iPhone Distribution",
            "PROVISIONING_PROFILE_SPECIFIER": "match AppStore com.ecosia.ecosiaapp",
        ], xcconfig: "Client/Ecosia/BuildSettingsConfigurations/Ecosia.xcconfig"),
        .release(name: "Development_TestFlight", settings: [
            "CODE_SIGN_IDENTITY": "iPhone Distribution",
            "PROVISIONING_PROFILE_SPECIFIER": "match AppStore com.ecosia.ecosiaapp.firefox",
        ], xcconfig: "Client/Ecosia/BuildSettingsConfigurations/EcosiaBeta.xcconfig"),
        .release(name: "Development_Firebase", settings: [
            "CODE_SIGN_IDENTITY": "iPhone Distribution",
            "PROVISIONING_PROFILE_SPECIFIER": "match AdHoc com.ecosia.ecosiaapp.firefox"
        ], xcconfig: "Client/Ecosia/BuildSettingsConfigurations/EcosiaBeta.xcconfig"),
    ]

    public static func target() -> Target {
        .target(
            name: "Client",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "$(MOZ_BUNDLE_ID)",
            infoPlist: .file(path: "Client/Info.plist"),
            sources: [
                .glob(
                    "Client/**/*.{swift,h,m}",
                    excluding: [
                        "Client/Assets/Search/get_supported_locales.swift",
                        "Client/Frontend/Browser/PrivateModeButton.swift",
                        "Client/Frontend/Browser/TranslationToastHandler.swift",
                        "Client/Frontend/Settings/Main/Support/StudiesToggleSetting.swift",
                        "Client/Frontend/Browser/Tabs/State/TabViewState.swift",
                        "Extensions/NotificationService/**/*.swift"
                    ]
                ),
                "Client/Frontend/Settings/Main/General/**/*.swift",
                "Client/IntroScreenManager.swift",
                "Client/ProfilePrefsReader.swift",
                "Client/CrashTracker.swift",
                "Client/Generated/**/*.swift",
                "Providers/**/*.swift",
                "Account/*.swift",
                // These three belong to the Account framework, as in upstream's project.
                .glob("RustFxA/**/*.swift", excluding: [
                    "RustFxA/Avatar.swift",
                    "RustFxA/PushNotificationSetup.swift",
                    "RustFxA/RustFirefoxAccounts.swift"
                ]),
                "WidgetKit/DownloadManager/DownloadLiveActivity.swift",
                "WidgetKit/OpenTabs/SimpleTab.swift",
                "Extensions/NotificationService/NotificationPayloads.swift"
            ],
            resources: [
                "Client/Assets/CC_Script/CC_Python_Update.py",
                "Client/Assets/CC_Script/Constants.ios.mjs",
                "Client/Assets/CC_Script/CreditCard.sys.mjs",
                "Client/Assets/CC_Script/CreditCardRuleset.sys.mjs",
                "Client/Assets/CC_Script/fathom.mjs",
                "Client/Assets/CC_Script/FieldScanner.sys.mjs",
                "Client/Assets/CC_Script/FormAutofill.ios.sys.mjs",
                "Client/Assets/CC_Script/FormAutofill.sys.mjs",
                "Client/Assets/CC_Script/FormAutofillChild.ios.sys.mjs",
                "Client/Assets/CC_Script/FormAutofillHandler.sys.mjs",
                "Client/Assets/CC_Script/FormAutofillHeuristics.sys.mjs",
                "Client/Assets/CC_Script/FormAutofillNameUtils.sys.mjs",
                "Client/Assets/CC_Script/FormAutofillSection.sys.mjs",
                "Client/Assets/CC_Script/FormAutofillUtils.sys.mjs",
                "Client/Assets/CC_Script/FormLikeFactory.sys.mjs",
                "Client/Assets/CC_Script/FormStateManager.sys.mjs",
                "Client/Assets/CC_Script/Helpers.ios.mjs",
                "Client/Assets/CC_Script/HeuristicsRegExp.sys.mjs",
                "Client/Assets/CC_Script/LabelUtils.sys.mjs",
                "Client/Assets/CC_Script/Overrides.ios.js",
                "Client/Assets/CC_Script/bergamot-translator.js",
                // Ecosia: 155.1 added `Client/Assets/reader-mode/` (fonts + Reader.css) alongside the
                // existing `Client/Assets/Fonts/` and `Client/Frontend/Reader/Resources/`. Every file in it
                // is byte-identical to one already bundled, and app resources land flat in Client.app, so
                // this glob picking up both makes the build fail with "Multiple commands produce ...".
                // Upstream doesn't hit this because their Xcode project lists resources explicitly.
                // The folder still has to ship, nested at `reader-mode/`: `BuildScripts.populateReaderModeScript`
                // copies it there, as upstream's "Populate reader-mode script" phase does.
                .glob(
                    pattern: "Client/Assets/**/*.{css,html,png,jpg,jpeg,pdf,otf,ttf}",
                    // Ecosia: Firefox 162.0's Fox Dash has a `theme.css` in each of `themes/normal` and
                    // `themes/christmas`, which would land flat in Client.app under one name. Upstream
                    // copies `FoxDash` as a folder (`FoxDashViewController` loads `FoxDash/index.html`);
                    // the folder reference below does the same.
                    excluding: ["Client/Assets/reader-mode/**", "Client/Assets/FoxDash/**"]
                ),
                // Ecosia: Fox Dash as a folder, as upstream copies it (see the exclusion above).
                .folderReference(path: "Client/Assets/FoxDash"),
                "Client/Assets/*.js",
                "Client/Assets/RemoteSettingsData/**/*.json",
                "Client/ContentBlocker/TrackingProtectionStats.js",
                "Client/Experiments/initial_experiments.json",
                "Client/Frontend/LottieFiles/**/*.json",
                "Client/Frontend/Reader/Resources/*.{html,css}",
                // Ecosia: The translations engine web view loads `translations://app/TranslationsEngine.html`
                // from the bundle. This was listed under sources as "TranslationsEngine.html", a path that
                // doesn't exist, so the page never shipped and every translation timed out.
                "Client/Frontend/UserContent/UserScripts/TranslationsEngine/TranslationsEngine.html",
                "Client/MailSchemes.plist",
                .glob(pattern: "Client/Assets/**/*.xcassets", excluding: [
                    "Client/Assets/Images.xcassets/AppIcon.appiconset",
                    "Client/Assets/Images.xcassets/AppIcon_Beta.appiconset",
                    "Client/Assets/Images.xcassets/AppIcon_Developer.appiconset"
                ]),
                "Client/Ecosia/**/*.{xib,xcassets,strings,stringsdict,ttf,otf}",
                .glob(pattern: "Client/*.lproj/**", excluding: ["Client/Extensions/**"]),
                "Shared/**/*.{strings, stringsdict}",
            ],
            scripts: BuildScripts.clientBuildScripts,
            dependencies: [
                .target(name: "ShareTo"),
                .target(name: "WidgetKitExtension"),
                .target(name: "Ecosia"),
                .target(name: "Account"),
                .target(name: "Storage"),
                .sdk(name: "Accelerate", type: .framework),
                .sdk(name: "AdServices", type: .framework, status: .optional),
                .sdk(name: "AdSupport", type: .framework),
                .sdk(name: "AuthenticationServices", type: .framework),
                .package(product: "AppAttestKit"),
                .package(product: "Common"),
                .package(product: "ComponentLibrary"),
                .package(product: "Fuzi"),
                .package(product: "GCDWebServers"),
                .package(product: "Glean"),
                .sdk(name: "iAd", type: .framework),
                .sdk(name: "ImageIO", type: .framework),
                .package(product: "Kingfisher"),
                .target(name: "Localizations"),
                .package(product: "Lottie"),
                .package(product: "MLPAKit"),
                .package(product: "MenuKit"),
                .package(product: "ModifiedCopy"),
                .package(product: "OnboardingKit"),
                .sdk(name: "PassKit", type: .framework),
                .package(product: "QuickAnswersKit"),
                .package(product: "Redux"),
                .target(name: "RustMozillaAppServices"),
                .sdk(name: "SafariServices", type: .framework),
                .package(product: "Sentry-Dynamic"),
                .package(product: "Shared"),
                .package(product: "SiteImageView"),
                .package(product: "SnapKit"),
                .package(product: "SummarizeKit"),
                .target(name: "Sync"),
                .package(product: "TabDataStore"),
                .package(product: "ToolbarKit"),
                .package(product: "UnifiedSearchKit"),
                .package(product: "VPNKit"),
                .package(product: "WebCompatReporterKit"),
                .sdk(name: "xml2", type: .library),
                .sdk(name: "z", type: .library),
                .package(product: "X509"),
                .package(product: "Adjust"),
                .package(product: "BrazeKit"),
                .package(product: "BrazeUI"),
                .package(product: "SnowplowTracker"),
            ],
            settings: .settings(
                base: BuildConfigurations.baseSettings.merging([
                    "SKIP_INSTALL": "NO",
                    "SWIFT_OBJC_BRIDGING_HEADER": "$(PROJECT_DIR)/Client/Client-Bridging-Header.h",
                    "HEADER_SEARCH_PATHS": ["$(inherited)", "$(SRCROOT)", "$(SRCROOT)/Client", "$(SRCROOT)/Client/Utils"],
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "INFOPLIST_KEY_UILaunchStoryboardName": "EcosiaLaunchScreen"
                ], uniquingKeysWith: { _, new in new }),
                configurations: clientConfigurations
            )
        )
    }
}
