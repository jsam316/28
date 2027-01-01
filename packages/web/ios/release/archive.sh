#!/bin/bash
# Builds the App Store version of the iOS app, unsigned, as $1 (an .xcarchive).
# BUILD_NUMBER must rise with every upload. Needs macOS with Xcode; run from the
# repository root after `npm ci` and building the engine.
set -euo pipefail

ARCHIVE=${1:?usage: archive.sh path/to/App.xcarchive}
APP_DIR=packages/web/ios/App

npm run build:ios -w packages/web
(cd packages/web && npx cap sync ios)

xcodebuild -project "$APP_DIR/App.xcodeproj" -scheme App -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/ios-release \
  -archivePath "$ARCHIVE" CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}" \
  CODE_SIGNING_ALLOWED=NO -quiet archive

# The app must talk to the live server and must not carry the test driver.
PAGES="$ARCHIVE/Products/Applications/App.app/public"
test ! -e "$PAGES/smoke.js"
grep -q 'wss://two8-db5h.onrender.com' "$PAGES/index.html"
if grep -q localhost:4000 "$PAGES/index.html"; then
  echo 'The release build points at a local server.' >&2
  exit 1
fi
/usr/libexec/PlistBuddy -c Print "$ARCHIVE/Products/Applications/App.app/Info.plist" \
  | grep -E 'CFBundle(DisplayName|Identifier|ShortVersionString|Version) '

# The watch app must be inside, with the same version, or Apple refuses both.
WATCH="$ARCHIVE/Products/Applications/App.app/Watch/WatchApp.app/Info.plist"
for key in CFBundleShortVersionString CFBundleVersion; do
  test "$(/usr/libexec/PlistBuddy -c "Print $key" "$WATCH")" = \
    "$(/usr/libexec/PlistBuddy -c "Print $key" "$ARCHIVE/Products/Applications/App.app/Info.plist")"
done
/usr/libexec/PlistBuddy -c Print "$WATCH" | grep -E 'CFBundle(DisplayName|Identifier) |WK|MinimumOS'
