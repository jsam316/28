#!/bin/bash
# Builds the App Store version of the iOS app as $1 (an .xcarchive), signed by
# nobody: Apple's signature is added when it is uploaded.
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

# An ad hoc signature, only to carry the list of Apple services the app uses.
# The export step copies it from here; without it Game Center would not work.
APP="$ARCHIVE/Products/Applications/App.app"
find "$APP/Watch" "$APP/Frameworks" -depth \( -name '*.app' -o -name '*.framework' -o -name '*.dylib' \) \
  -exec codesign --force --sign - {} \; 2>/dev/null || true
codesign --force --sign - --entitlements "$APP_DIR/App/App.entitlements" "$APP"
codesign --verify --deep --strict "$APP"
codesign --display --entitlements - --xml "$APP" | grep -q com.apple.developer.game-center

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
