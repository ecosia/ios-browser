---
paths:
  - "firefox-ios/{Account,CredentialProvider,Extensions,FxA,Providers,Push,RustFxA,Shared,Storage,Sync,WidgetKit,firefox-ios-tests}/**"
  - "firefox-ios/Client/{Application,Assets,Configuration,ContentBlocker,Coordinators,Entitlements,Experiments,Extensions,FeatureFlags,Frontend,Generated,Glean,Helpers,Nimbus,Protocols,Redux,TabManagement,Telemetry,Utils}/**"
  - "firefox-ios/Client/*.{swift,h}"
  - "BrowserKit/**"
---

# Firefox core files

These files are Firefox core. `firefox-ios/Client/Ecosia/` is Ecosia-owned and isn't covered by this rule.

- Ask the user before editing a Firefox core file or `BrowserKit/`. Prefer a `+Ecosia` extension in `firefox-ios/Client/Ecosia/Extensions/`.
- Mark added code with `// Ecosia: <reason>`. To replace Firefox code, comment it out in a `/* Ecosia: <reason> … */` block and put the replacement right after it.
- Don't widen the access level of a Firefox `private` member for an Ecosia extension.

Details: `firefox-ios/Ecosia/Ecosia.docc/agents/ARCHITECTURE.md`
