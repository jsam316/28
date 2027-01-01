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

WATCHES=$(xcrun simctl list devices available | grep 'Apple Watch')
echo "$WATCHES"

test_on() {
  xcodebuild -project "$APP_DIR/App.xcodeproj" -scheme WatchApp -configuration Debug \
    -destination "platform=watchOS Simulator,id=$1" -derivedDataPath build/watch \
    -resultBundlePath "$2.xcresult" CODE_SIGNING_ALLOWED=NO -quiet test
}

# The smallest screen, where the layout is most likely to break, and a large one.
failed=0
for size in 40mm 46mm; do
  device=$(grep "($size)" <<< "$WATCHES" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}')
  # Only one simulator at a time, fully started: a second one booting beside it
  # leaves the Mac too slow for the test to find the first button.
  xcrun simctl shutdown all
  xcrun simctl bootstatus "$device" -b
  passed=yes
  test_on "$device" "$OUT/$size" || passed=no
  echo "$size passed: $passed"
  xcrun xcresulttool export attachments --path "$OUT/$size.xcresult" --output-path "$OUT/$size" || true
  if [ $passed = no ]; then
    failed=1
    xcrun xcresulttool get test-results tests --path "$OUT/$size.xcresult" || true
    for report in ~/Library/Logs/DiagnosticReports/WatchApp*; do
      [ -e "$report" ] && head -c 12000 "$report"
    done
  fi
  rm -rf "$OUT/$size.xcresult"
done
exit $failed
