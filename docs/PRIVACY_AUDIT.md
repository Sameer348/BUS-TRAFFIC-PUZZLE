# Privacy Audit — Bus Rush 1.0 (1)

Date: 12 December 2026. Scope: every file in this repository and the Debug build of the app.

## Result

**Passed.** The app collects no data, sends nothing off the device and asks for no permissions.

## What was checked

| Area | Method | Finding |
|---|---|---|
| Swift sources (`BusRush/**/*.swift`) | `Tools/privacy_audit.sh` greps for network, ads, analytics, tracking, permission, cloud and purchase APIs | None found. No `URLSession`, `URLRequest`, `Network`, `WebKit`, sockets or web URLs in app code. |
| Third-party SDKs | Grep for AdMob, Unity Ads, Firebase, Crashlytics, Facebook, AppsFlyer, Adjust, Mixpanel, Amplitude, Segment, Sentry | None. |
| Package dependencies | Looked for `Package.resolved`, `XCRemoteSwiftPackageReference`, `Podfile`, `Cartfile` | None. The project has no Swift packages. |
| Xcode project configuration | `project.pbxproj` reviewed | Only Apple frameworks (SwiftUI, SpriteKit, AVFoundation, UIKit). `ITSAppUsesNonExemptEncryption = NO`. |
| Entitlements | Looked for `*.entitlements` | None. No capabilities (no iCloud, Game Center, push or networking extensions). |
| Info.plist | Built `Info.plist` checked by the `PrivacyTests` unit test | No `*UsageDescription` keys, no `UIBackgroundModes`, no `NSAppTransportSecurity`, no `SKAdNetworkItems`, no `GADApplicationIdentifier`. |
| Privacy manifest | `PrivacyInfo.xcprivacy` checked by unit test | `NSPrivacyTracking = false`, no tracking domains, no collected data types, no required-reason APIs. |
| Required-reason APIs | Code review | `UserDefaults`, file-timestamp, boot-time and disk-space APIs are not used. The audio throttle uses `Date`, not `systemUptime`. |
| Advertising ID / ATT | Grep | `ASIdentifierManager`, `AppTrackingTransparency` and `identifierForVendor` are not used. |
| Background tasks | Code review | None. Music pauses when the app goes to the background. |
| Embedded frameworks | `PrivacyTests.testNoThirdPartyFrameworksAreEmbedded` | None besides the Swift and XCTest runtime in test builds. |
| Local storage | Code review of `ProgressStore` | One JSON file at `Application Support/BusRush/progress.json` with progress, settings and stats. No personal data. No iCloud or CloudKit. |
| Bundled content | `PrivacyTests.testAllGameContentIsBundled` | All audio is in the bundle. Levels are generated on the device from their number. |

## App Store privacy label

Choose **Data Not Collected**.
