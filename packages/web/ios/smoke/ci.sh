#!/bin/bash
# Builds the iOS app, runs it in a simulator against a game server on this
# machine, and checks solo play, saved games, online play, invite links, the
# statistics screen and the guided game. Used by the iOS workflow; needs macOS with Xcode. Run from the repository root after
# `npm ci` and building the engine and server. It edits the generated app
# folder and Info.plist, so discard those changes if you run it on your own Mac.
set -euo pipefail

APP_ID=com.twentyeightgame.app
APP_DIR=packages/web/ios/App
OUT=${1:-ios-smoke}
DEVICE=${DEVICE:-iPhone 17}
mkdir -p "$OUT"

# Bundle pages that talk to the local server, and add the test driver.
VITE_SERVER_URL=http://localhost:4000 npm run build:ios -w packages/web
(cd packages/web && npx cap sync ios)
cp packages/web/ios/smoke/driver.js "$APP_DIR/App/public/smoke.js"
sed -i '' 's#</body>#<script type="module" src="./smoke.js"></script></body>#' "$APP_DIR/App/public/index.html"
/usr/libexec/PlistBuddy -c 'Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true' "$APP_DIR/App/Info.plist"

xcodebuild -project "$APP_DIR/App.xcodeproj" -scheme App -configuration Debug \
  -destination "platform=iOS Simulator,name=$DEVICE" -derivedDataPath build/ios \
  CODE_SIGNING_ALLOWED=NO -quiet build

PORT=4000 node packages/server/dist/index.js > "$OUT/server.log" 2>&1 &
SERVER=$!
trap 'kill $SERVER' EXIT

xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl install "$DEVICE" build/ios/Build/Products/Debug-iphonesimulator/App.app

# iOS asks "Open in Kunukku 28?" when something outside the app opens its link,
# and nothing here can tap the answer, so record it as already given.
xcrun simctl spawn "$DEVICE" defaults write com.apple.launchservices.schemeapproval \
  'com.apple.CoreSimulator.CoreSimulatorBridge-->kunukku28' -string $APP_ID

prefs() {
  plutil -p "$(xcrun simctl get_app_container "$DEVICE" $APP_ID data)/Library/Preferences/$APP_ID.plist" 2>/dev/null || true
}

failed=0
for step in 1 2 3 4 5 6 7; do
  xcrun simctl launch --terminate-running-process "$DEVICE" $APP_ID
  if [ "$step" = 5 ]; then
    sleep 5
    xcrun simctl openurl "$DEVICE" 'kunukku28://join?room=TEST28'
  fi
  result=''
  for _ in $(seq 45); do
    sleep 1
    result=$(prefs | grep "smoke\.$step\"" || true)
    [ -n "$result" ] && break
  done
  sleep 1
  xcrun simctl io "$DEVICE" screenshot "$OUT/step-$step.png"
  echo "step $step: ${result:-no result}"
  if [[ "$result" != *'"ok: '* ]]; then
    failed=1
    echo "on screen at step $step:"
    swift packages/web/ios/smoke/screen-text.swift "$OUT/step-$step.png" || true
  fi
done
exit $failed
