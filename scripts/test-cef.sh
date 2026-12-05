#!/bin/bash
# Tests of the Chromium engine (task 15.8): the engine contract's, the same as on WebKit, and CEF's own. Chromium needs an
# app around it: the package's ContractApp, put in one with the framework and the helpers of the Matcha Chromium app,
# which must have been built (scheme Matcha Chromium, Debug). Its arguments go to Swift Testing (--filter Blocker).
set -euo pipefail

cd "$(dirname "$0")/.."

BUILT="build/Build/Products/Debug/Matcha Chromium.app/Contents/Frameworks"
[[ -d "$BUILT" ]] || {
    echo "Matcha Chromium n'est pas compilé." >&2
    exit 1
}
PACKAGE="Packages/MatchaEngineCEF"
swift build --package-path "$PACKAGE" --product ContractApp
PRODUCTS="$(swift build --package-path "$PACKAGE" --show-bin-path)"

IDENTIFIER="com.matchabrowser.matcha.cef-tests"
APP="build/cef/tests/ContractApp.app"
CONTENTS="$APP/Contents"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources" "$CONTENTS/Frameworks"
rsync -a --delete --exclude 'MatchaKit.framework' --exclude 'libMatchaKit.dylib' "$BUILT/" "$CONTENTS/Frameworks/"
cp "$PRODUCTS/libMatchaKit.dylib" "$CONTENTS/Frameworks/"
cp -R "$PRODUCTS"/*.bundle "$CONTENTS/Resources/"
# CEF finds its helpers by the name of the app's executable.
EXECUTABLE="$CONTENTS/MacOS/Matcha Chromium"
cp "$PRODUCTS/ContractApp" "$EXECUTABLE"
cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Matcha Chromium</string>
    <key>CFBundleIdentifier</key><string>$IDENTIFIER</string>
    <key>CFBundleName</key><string>ContractApp</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>NSPrincipalClass</key><string>MatchaCEFApplication</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$CONTENTS/Frameworks/libMatchaKit.dylib" 2> /dev/null
codesign --force --sign - "$APP" 2> /dev/null

# Its own data, erased before and after.
DATA="$HOME/Library/Application Support/$IDENTIFIER"
trap 'rm -rf "$DATA"' EXIT
rm -rf "$DATA"

# Swift Testing comes with Xcode, not with the app. The mock keychain: Chromium would ask for the user's.
DEVELOPER="$(xcode-select -p)/Platforms/MacOSX.platform/Developer"
DYLD_FRAMEWORK_PATH="$DEVELOPER/Library/Frameworks" DYLD_LIBRARY_PATH="$DEVELOPER/usr/lib" \
    "$EXECUTABLE" --use-mock-keychain --no-parallel "$@"
