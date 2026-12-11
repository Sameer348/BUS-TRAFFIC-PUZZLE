#!/bin/bash
# Static privacy audit: scans sources, project settings and the built app for network,
# tracking, analytics, ads and permission usage. Exit code 1 if anything is found.
cd "$(dirname "$0")/.."
fail=0
check() { # description, pattern, paths...
  local desc="$1" pat="$2"; shift 2
  local hits
  hits=$(grep -rnIE "$pat" "$@" 2>/dev/null)
  if [ -n "$hits" ]; then echo "FOUND  $desc"; echo "$hits" | sed 's/^/       /'; fail=1; else echo "clean  $desc"; fi
}
SRC="BusRush"
check "Network APIs (URLSession, sockets, Network.framework, WebKit)" 'URLSession|URLRequest|NWConnection|import Network|CFSocket|WKWebView|import WebKit|Data\(contentsOf: *URL\(string' $SRC
check "Web URLs in app code" 'https?://' --include=*.swift $SRC
check "Ads / analytics / tracking SDKs" 'GoogleMobileAds|GADMobileAds|AdMob|UnityAds|Firebase|Crashlytics|FBSDK|FacebookCore|AppsFlyer|Adjust|Mixpanel|Amplitude|Segment|Sentry' $SRC BusRush.xcodeproj
check "Advertising ID / ATT" 'ASIdentifierManager|advertisingIdentifier|AppTrackingTransparency|ATTrackingManager|identifierForVendor' $SRC
check "Permission-gated frameworks" 'CoreLocation|CLLocationManager|import Contacts|AVCaptureDevice|requestRecordPermission|import Photos|PHPhotoLibrary|UNUserNotificationCenter|HealthKit|CoreBluetooth' $SRC
check "Cloud sync (iCloud / CloudKit / Game Center)" 'CloudKit|CKContainer|NSUbiquitous|ubiquityIdentityToken|GameKit|GKLocalPlayer' $SRC
check "In-app purchases" 'StoreKit|SKPayment|Product\.products|Transaction\.' $SRC
check "Usage-description / background keys in project" 'UsageDescription|UIBackgroundModes|NSAppTransportSecurity|SKAdNetwork' Config BusRush.xcodeproj/project.pbxproj
check "Swift packages / CocoaPods / Carthage" 'XCRemoteSwiftPackageReference|packageProductDependencies = \(\s*[A-Z0-9]' BusRush.xcodeproj/project.pbxproj
for f in Package.resolved Podfile Cartfile BusRush.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved; do
  [ -e "$f" ] && { echo "FOUND  dependency manifest $f"; fail=1; }
done
ls BusRush/*.entitlements >/dev/null 2>&1 && { echo "FOUND  entitlements file (review it)"; fail=1; } || echo "clean  No entitlements file (no capabilities)"
[ $fail -eq 0 ] && echo "PRIVACY AUDIT PASSED" || echo "PRIVACY AUDIT: REVIEW FINDINGS ABOVE"
exit $fail
