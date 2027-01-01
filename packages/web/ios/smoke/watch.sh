#!/bin/bash
# Builds the watch app, plays a round of it in an Apple Watch simulator, and
# saves the screenshots to $1. $2 is the screen size, such as 46mm. Used by the
# iOS workflow; needs macOS with Xcode. Run from the repository root after
# `npm ci` and building the engine.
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

# Start the watch before the build, so that it has settled when the test needs
# it: a watch still starting up refuses to open apps. The wait has a limit
# in case it never reports ready.
xcrun simctl boot "$DEVICE"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
build() {
  limit 480 xcodebuild -project "$APP_DIR/App.xcodeproj" -scheme WatchApp -configuration Debug \
    -destination "platform=watchOS Simulator,id=$DEVICE" -derivedDataPath build/watch \
    CODE_SIGNING_ALLOWED=NO -quiet "$@"
}
build build-for-testing
limit 180 xcrun simctl bootstatus "$DEVICE" || echo 'Gave up waiting for the watch to start.'

# What the Mac is busy with, in case the test stalls.
(while sleep 20; do date; top -l 1 -o mem -n 8 -stats pid,command,cpu,mem | tail -n +4; done) > "$OUT/load.txt" &
LOAD=$!
trap 'kill $LOAD' EXIT

passed=yes
build -resultBundlePath "$OUT/result.xcresult" test-without-building || passed=no
echo "$SIZE passed: $passed"

xcrun xcresulttool export attachments --path "$OUT/result.xcresult" --output-path "$OUT/$SIZE" || true
if [ $passed = no ]; then
  tail -60 "$OUT/load.txt"
  xcrun xcresulttool get test-results tests --path "$OUT/result.xcresult" || true
  for report in ~/Library/Logs/DiagnosticReports/WatchApp*; do
    [ -e "$report" ] && head -c 12000 "$report"
  done
fi
rm -rf "$OUT/result.xcresult"
[ $passed = yes ]
