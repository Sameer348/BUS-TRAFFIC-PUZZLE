#!/bin/bash
# Captures App Store screenshots from the iOS Simulator using DEBUG-only launch arguments.
# Usage: bash Tools/take_screenshots.sh <simulator-udid> <iphone|ipad>
# Build first:  xcodebuild -project BusRush.xcodeproj -scheme BusRush -destination "platform=iOS Simulator,id=<udid>" -derivedDataPath build build
set -e
cd "$(dirname "$0")/.."
UDID="$1"; KIND="$2"
APP="build/Build/Products/Debug-iphonesimulator/BusRush.app"
BID="com.yourcompany.busrush"
OUT="store/screenshots/$KIND"
mkdir -p "$OUT"
xcrun simctl install "$UDID" "$APP"
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true

# Keep any progress already on this simulator and put it back afterwards.
DATA=$(xcrun simctl get_app_container "$UDID" "$BID" data 2>/dev/null || true)
SAVE="$DATA/Library/Application Support/BusRush/progress.json"
BACKUP=$(mktemp)
[ -f "$SAVE" ] && cp "$SAVE" "$BACKUP" || rm -f "$BACKUP"

shot() { # name, wait, args...
  local name="$1" wait="$2"; shift 2
  xcrun simctl terminate "$UDID" "$BID" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BID" -BRScreenshot -BRUnlock 143 "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
  echo "saved $OUT/$name.png"
}

shot 01-gameplay 4 -BRScreen game -BRLevel 142 -BRAutoplay 5
shot 02-menu 3 -BRScreen menu
shot 03-expert 4 -BRScreen game -BRLevel 420 -BRAutoplay 7
shot 04-levels 3 -BRScreen levels
shot 05-tutorial 4 -BRScreen game -BRLevel 2
shot 06-rewards 3 -BRScreen rewards

xcrun simctl terminate "$UDID" "$BID" >/dev/null 2>&1 || true
if [ -f "${BACKUP:-/nonexistent}" ]; then cp "$BACKUP" "$SAVE"; rm -f "$BACKUP"; else rm -f "$SAVE"; fi
xcrun simctl status_bar "$UDID" clear || true
