# Architecture & Firefox Fork Conventions

This is a fork of Mozilla Firefox iOS. Keep changes to Firefox core small to reduce upstream merge conflicts.

## Key Directories

| Path | Purpose |
|---|---|
| `firefox-ios/Ecosia/` | **Ecosia framework**: isolated Ecosia logic (analytics, core models, networking, feature management, UI). New Ecosia code goes here. |
| `firefox-ios/Client/Ecosia/` | Ecosia code inside the Client target (extensions on Firefox classes, NTP, settings, wallpapers). Legacy location; prefer the framework. |
| `firefox-ios/Client/` | Firefox Client app. Ecosia changes are marked with `// Ecosia:` comments. |
| `firefox-ios/EcosiaTests/` | Ecosia unit and snapshot tests. |
| `BrowserKit/` | Shared Firefox Swift package (Common, Redux, SiteImageView, TabDataStore, WebEngine, …). Ask before changing it. |

## Ecosia Framework Modules (`firefox-ios/Ecosia/`)

- **Core/**: `User`, environments, `HTTPClient`, `Statistics`, `SearchesCounter`, `Navigation`, `EcosiaLogger`
- **Analytics/**: Snowplow analytics via `Analytics.shared`
- **FeatureManagement/Unleash/**: `Experiments/` for A/B experiments, `FeatureFlags/` for remote on/off toggles
- **Braze/**: push notifications (`BrazeService`)
- **UI/**: SwiftUI/UIKit design system, NTP components, settings, onboarding

## Extending Firefox Classes

Add behaviour to a Firefox class in a `+Ecosia` extension file under `firefox-ios/Client/Ecosia/Extensions/` (e.g. `BrowserViewController+Ecosia.swift`) instead of editing the original file.

## Marking Changes in Firefox Files

Use `// Ecosia: <reason>` above added code. To replace Firefox code, comment it out in a `/* Ecosia: <reason> … */` block and put the replacement right after it, so upstream merges keep the context:

```swift
/* Ecosia: Match the Ecosia app version
let appVersionPredicate = (appVersionString?.contains("Firefox") ?? false) == true
*/
let appVersionPredicate = (appVersionString?.contains("Ecosia") ?? false) == true
```

## Environment Detection

`firefox-ios/Ecosia/Core/Environment/Environment.swift` picks the environment from the bundle ID:

- `com.ecosia.ecosiaapp` → production
- `com.ecosia.ecosiaapp.firefox` → staging
- anything else → debug
