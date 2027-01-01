#!/bin/bash
# Builds the watch app, plays a round of it in an Apple Watch simulator, and
# saves the screenshots to $1. $2 is the screen size. Used by the iOS workflow; needs macOS with Xcode. Run from
# the repository root after `npm ci` and building the engine.
set -euo pipefail

APP_DIR=packages/web/ios/App
OUT=${1:-watch-smoke}
mkdir -p "$OUT"

# Xcode opens the project only once the iPhone app's packages are in place.
npm run build:ios -w packages/web
(cd packages/web && npx cap sync ios)

SIZE=${2:-40mm}
WATCHES=$(xcrun simctl list devices available | grep 'Apple Watch')
echo "$WATCHES"
DEVICE=$(grep "($SIZE)" <<< "$WATCHES" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}')

passed=yes
xcodebuild -project "$APP_DIR/App.xcodeproj" -scheme WatchApp -configuration Debug \
  -destination "platform=watchOS Simulator,id=$DEVICE" -derivedDataPath build/watch \
  -resultBundlePath "$OUT/result.xcresult" CODE_SIGNING_ALLOWED=NO -quiet test || passed=no
echo "$SIZE passed: $passed"

xcrun xcresulttool export attachments --path "$OUT/result.xcresult" --output-path "$OUT/$SIZE" || true
if [ $passed = no ]; then
  xcrun xcresulttool get test-results tests --path "$OUT/result.xcresult" || true
  for report in ~/Library/Logs/DiagnosticReports/WatchApp*; do
    [ -e "$report" ] && head -c 12000 "$report"
  done
fi
rm -rf "$OUT/result.xcresult"
[ $passed = yes ]
