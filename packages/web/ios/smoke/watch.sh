#!/bin/bash
# Builds the watch app, plays a round of it in an Apple Watch simulator, and
# saves the screenshots to $1. Used by the iOS workflow; needs macOS with Xcode. Run from
# the repository root after `npm ci` and building the engine.
set -euo pipefail

APP_DIR=packages/web/ios/App
OUT=${1:-watch-smoke}
mkdir -p "$OUT"

# Xcode opens the project only once the iPhone app's packages are in place.
npm run build:ios -w packages/web
(cd packages/web && npx cap sync ios)

# The smallest screen, where the layout is most likely to break.
WATCHES=$(xcrun simctl list devices available | grep 'Apple Watch')
echo "$WATCHES"
DEVICE=$({ grep '(40mm)' <<< "$WATCHES" || echo "$WATCHES"; } | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}')

result=0
xcodebuild -project "$APP_DIR/App.xcodeproj" -scheme WatchApp -configuration Debug \
  -destination "platform=watchOS Simulator,id=$DEVICE" -derivedDataPath build/watch \
  -resultBundlePath "$OUT/result.xcresult" CODE_SIGNING_ALLOWED=NO -quiet test || result=$?

xcrun xcresulttool export attachments --path "$OUT/result.xcresult" --output-path "$OUT/shots" || true
if [ $result -ne 0 ]; then
  xcrun xcresulttool get test-results tests --path "$OUT/result.xcresult" || true
  for report in ~/Library/Logs/DiagnosticReports/WatchApp*; do
    [ -e "$report" ] && head -c 12000 "$report"
  done
fi
rm -rf "$OUT/result.xcresult"
exit $result
