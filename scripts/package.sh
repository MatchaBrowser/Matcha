#!/bin/bash
# Builds a Matcha disk image to install by hand, not notarized: universal Release build (Apple silicon and Intel;
# Chromium inside for Apple silicon only, as CEF's download) with its entitlements (camera, microphone…), signed with
# the Developer ID certificate named by MATCHA_SIGNING_IDENTITY (SHA-1 or full name), otherwise ad hoc. The version and build numbers are given to
# xcodebuild (the project isn't modified). Run by GitHub Actions for each published release, to which it adds the
# image (.github/workflows/release.yml). The notarized path is scripts/release.sh.
#
#   scripts/package.sh 1.2.0          →  build/package/1.2.0/Matcha-1.2.0-unnotarized.dmg and its SHA-256
#   scripts/package.sh 1.2.0-beta.1   →  same, the app says 1.2.0
#
# The image's name never is the notarized one's (Matcha-1.2.0.dmg, review DI2): it can't take its place in a release.
# A Developer ID signature keeps the same identity from one version to the next (review DI7): the keychain items and
# the camera, microphone and notification permissions stay; an ad hoc one changes at each build. Not notarized, macOS
# blocks the first opening either way (System Settings > Privacy & Security > Open Anyway).
set -euo pipefail

cd "$(dirname "$0")/.."

ARCHITECTURES=(arm64 x86_64)

if [[ $# -ne 1 || ! "$1" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(-[0-9A-Za-z.]+)?$ ]]; then
    sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
fi

VERSION="$1"
# The app's version has numbers only: “1.2.0-beta.1” gives 1.2.0.
SHORT_VERSION="${VERSION%%-*}"
# Always increasing, like scripts/release.sh: the number of commits.
BUILD="$(git rev-list --count HEAD)"
WORK="build/package/$VERSION"
APP="$WORK/DerivedData/Build/Products/Release/Matcha.app"
DMG="$WORK/Matcha-$VERSION-unnotarized.dmg"
IDENTITY="${MATCHA_SIGNING_IDENTITY:-}"

step() {
    printf '\n▸ %s\n' "$1"
}

fail() {
    echo "✗ $1" >&2
    exit 1
}

rm -rf "$WORK"
mkdir -p "$WORK"

if [[ -n "$IDENTITY" ]]; then
    # The certificate's team, read from its name (“Developer ID Application: … (TEAM)”). `awk` reads to the end:
    # closing the pipe early would fail `security` (SIGPIPE, `pipefail`).
    TEAM="$(security find-identity -v -p codesigning | awk -v identity="$IDENTITY" '
        index($0, identity) && /"Developer ID Application: / && !found { found = 1; sub(/.*\(/, ""); sub(/\)".*/, ""); print }')"
    [[ -n "$TEAM" ]] || fail "certificat « Developer ID Application » introuvable : $IDENTITY"
    SIGNING=(CODE_SIGN_IDENTITY="$IDENTITY" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="$TEAM" OTHER_CODE_SIGN_FLAGS=--timestamp)
    SIGNATURE="Developer ID ($TEAM)"
else
    # “Sign to Run Locally”: no team, the entitlements stay.
    SIGNING=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=)
    IDENTITY="-"
    SIGNATURE="ad hoc"
fi

# No provisioning profile here: the entitlements that need one (passkeys, task 8.6) are left out. An absolute path: the
# setting reaches the packages' targets too, whose relative paths start from their own folder.
SIGNING+=(CODE_SIGN_ENTITLEMENTS="$PWD/Config/Matcha-Unprovisioned.entitlements")

step "Compilation Release de Matcha $SHORT_VERSION ($BUILD, ${ARCHITECTURES[*]}), signée $SIGNATURE"
xcodebuild -project Matcha.xcodeproj -scheme "Matcha" -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$WORK/DerivedData" MARKETING_VERSION="$SHORT_VERSION" CURRENT_PROJECT_VERSION="$BUILD" \
    MATCHA_RELEASE_VERSION="$VERSION" ARCHS="${ARCHITECTURES[*]}" "${SIGNING[@]}" build > "$WORK/build.log" 2>&1 || {
    grep -E "error:" "$WORK/build.log" | sort -u || true
    fail "compilation en échec (journal : $WORK/build.log)"
}

step "Signature sans droit de débogage"
# Xcode adds `get-task-allow` (a debugger may attach) to an ad hoc signature, and turning that off
# (CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO) drops every entitlement: signed again with the same ones, less that.
codesign --display --xml --entitlements "$WORK/entitlements.plist" "$APP" 2>/dev/null
/usr/libexec/PlistBuddy -c "Delete :com.apple.security.get-task-allow" "$WORK/entitlements.plist" > /dev/null 2>&1 || true
TIMESTAMP=()
[[ "$IDENTITY" == "-" ]] || TIMESTAMP=(--timestamp)
# Sparkle (task 8.4): Xcode signs the framework it embeds, not the programs inside (only an archive's export does), which
# would stay signed ad hoc by Sparkle. From the inside out, as its documentation says (never `--deep`).
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
# Without it, people who installed this version would never get another one.
[[ -d "$SPARKLE" ]] || fail "Sparkle n'est pas dans l'app : le lier à la cible « Matcha » dans Xcode"
for item in XPCServices/Installer.xpc XPCServices/Downloader.xpc Autoupdate Updater.app ""; do
    # Only the downloader keeps its entitlements (its sandbox).
    PRESERVE=()
    [[ "$item" != *Downloader.xpc ]] || PRESERVE=(--preserve-metadata=entitlements)
    codesign --force --sign "$IDENTITY" ${TIMESTAMP[@]+"${TIMESTAMP[@]}"} ${PRESERVE[@]+"${PRESERVE[@]}"} --options runtime \
        "$SPARKLE/Versions/B/$item" 2>/dev/null || fail "signature de Sparkle impossible : $item"
done
# An ad hoc signature has no team: the hardened runtime would refuse to load the frameworks.
[[ "$IDENTITY" != "-" ]] || /usr/libexec/PlistBuddy \
    -c "Add :com.apple.security.cs.disable-library-validation bool true" "$WORK/entitlements.plist"
codesign --force --sign "$IDENTITY" ${TIMESTAMP[@]+"${TIMESTAMP[@]}"} --options runtime \
    --entitlements "$WORK/entitlements.plist" "$APP" 2>/dev/null

step "Vérifications"
codesign --verify --deep --strict "$APP" || fail "signature invalide"
entitlements=$(codesign --display --entitlements - "$APP" 2>/dev/null || true)
# Chromium can't run in the App Sandbox; its processes have sandboxes of their own.
grep -q "com.apple.security.app-sandbox" <<< "$entitlements" && fail "l'app est dans le bac à sable : Chromium n'y démarre pas"
helpers=0
for helper in "$APP/Contents/Frameworks/"*Helper*.app; do
    [[ -d "$helper" ]] || fail "Chromium n'est pas dans l'app (phase « Embed CEF »)"
    helpers=$((helpers + 1))
    # Each helper is an app of its own for notarization.
    codesign --verify --strict "$helper" || fail "signature invalide : $(basename "$helper")"
    details=$(codesign --display --verbose=2 --entitlements - "$helper" 2>&1 || true)
    grep -q "get-task-allow" <<< "$details" && fail "$(basename "$helper") garde un droit de débogage"
    [[ "$IDENTITY" == "-" ]] || { grep -q "flags=.*runtime" <<< "$details" && grep -q "^Timestamp=" <<< "$details"; } \
        || fail "$(basename "$helper") ne passerait pas la notarisation (runtime, horodatage)"
done
grep -q "get-task-allow" <<< "$entitlements" && fail "l'app garde un droit de débogage (get-task-allow)"
archs=$(lipo -archs "$APP/Contents/MacOS/Matcha")
for architecture in "${ARCHITECTURES[@]}"; do
    [[ " $archs " == *" $architecture "* ]] || fail "$architecture manque : $archs"
done
if [[ "$IDENTITY" != "-" ]]; then
    signer=$(codesign --display --verbose=2 "$APP" 2>&1 || true)
    grep -q "^TeamIdentifier=$TEAM$" <<< "$signer" || fail "l'app n'est pas signée par l'équipe $TEAM"
    for item in XPCServices/Installer.xpc XPCServices/Downloader.xpc Autoupdate Updater.app; do
        signer=$(codesign --display --verbose=2 "$SPARKLE/Versions/B/$item" 2>&1 || true)
        grep -q "^TeamIdentifier=$TEAM$" <<< "$signer" || fail "Sparkle ($item) n'est pas signé par l'équipe $TEAM"
    done
fi
echo "✓ signée $SIGNATURE, $archs, Chromium et ses $helpers apps auxiliaires"

step "Image disque"
ROOT="$WORK/image"
mkdir -p "$ROOT"
ditto "$APP" "$ROOT/Matcha.app"
# Chromium makes the image heavy: smaller with LZMA, slower to make and to open.
FORMAT=ULMO
ln -s /Applications "$ROOT/Applications"
# hdiutil sometimes finds the volume busy on GitHub's machines: a few tries.
for attempt in 1 2 3; do
    if hdiutil create -volname "Matcha $VERSION" -srcfolder "$ROOT" -format "$FORMAT" -ov "$DMG" > "$WORK/hdiutil.log" 2>&1; then
        break
    fi
    [[ $attempt == 3 ]] && { cat "$WORK/hdiutil.log"; fail "image disque impossible à créer"; }
    sleep 5
done
[[ "$IDENTITY" == "-" ]] || codesign --sign "$IDENTITY" --timestamp "$DMG"
shasum -a 256 "$DMG" | awk '{ print $1 }' > "$DMG.sha256"
echo "✓ $DMG ($(du -h "$DMG" | awk '{ print $1 }' | tr -d ' '))"
echo "  SHA-256 : $(cat "$DMG.sha256")"
