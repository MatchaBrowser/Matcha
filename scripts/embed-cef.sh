#!/bin/bash
# Build phase "Embed CEF" of the Matcha Chromium target (task 15.2): puts CEF's framework and the helper apps in the
# app's Frameworks folder, then signs them with the app's identity, before Xcode signs the app itself.
#   - CEF: scripts/fetch-cef.sh (downloaded once into build/cef);
#   - the helpers: Packages/MatchaEngineCEF/Helper, built by CMake into build/cef/helpers, one per kind of process
#     (" Helper", " Helper (GPU)", " Helper (Renderer)", " Helper (Plugin)", " Helper (Alerts)"), named after the
#     app's executable as CEF expects.
# Needs cmake (brew install cmake). Run by Xcode: its variables say where the app is and how to sign it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Xcode's build phases don't see Homebrew's tools.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
command -v cmake >/dev/null || {
    echo "error: cmake is missing: brew install cmake" >&2
    exit 1
}
: "${TARGET_BUILD_DIR:?run by Xcode}" "${FRAMEWORKS_FOLDER_PATH:?}" "${EXECUTABLE_NAME:?}" "${PRODUCT_BUNDLE_IDENTIFIER:?}"

CEF_ROOT="$("$ROOT/scripts/fetch-cef.sh")"
FRAMEWORK="Chromium Embedded Framework.framework"
DESTINATION="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH"
HELPERS_BUILD="$ROOT/build/cef/helpers"
mkdir -p "$DESTINATION"

# The helpers, built again only when their name or sources changed.
cmake -S "$ROOT/Packages/MatchaEngineCEF/Helper" -B "$HELPERS_BUILD" -G Xcode -DCEF_ROOT="$CEF_ROOT" \
    -DHELPER_APP_NAME="$EXECUTABLE_NAME" -DHELPER_BUNDLE_ID="$PRODUCT_BUNDLE_IDENTIFIER.helper" >"$HELPERS_BUILD.log" 2>&1 \
    || { tail -20 "$HELPERS_BUILD.log" >&2; exit 1; }
# Xcode's own variables would steer this other build: it gets a clean environment.
env -i PATH="$PATH" HOME="$HOME" cmake --build "$HELPERS_BUILD" --config Release >>"$HELPERS_BUILD.log" 2>&1 \
    || { grep -E "error:|BUILD FAILED" "$HELPERS_BUILD.log" | head -20 >&2; exit 1; }

# CEF's framework comes flat (binary, Libraries, Resources); Xcode's validation of the app wants the Mac's usual layout:
# everything in Versions/A, reached through links.
VERSIONED="$ROOT/build/cef/framework/$FRAMEWORK"
if [ ! -e "$VERSIONED/Versions/A/Resources/Info.plist" ] || [ "$CEF_ROOT/Release/$FRAMEWORK" -nt "$VERSIONED" ]; then
    rm -rf "$VERSIONED"
    mkdir -p "$VERSIONED/Versions"
    cp -R "$CEF_ROOT/Release/$FRAMEWORK" "$VERSIONED/Versions/A"
    ln -s A "$VERSIONED/Versions/Current"
    for item in "Chromium Embedded Framework" Libraries Resources; do
        ln -s "Versions/Current/$item" "$VERSIONED/$item"
    done
fi
rsync -a --delete "$VERSIONED/" "$DESTINATION/$FRAMEWORK/"
SUFFIXES=("" " (Alerts)" " (GPU)" " (Plugin)" " (Renderer)")
for suffix in "${SUFFIXES[@]}"; do
    helper="$EXECUTABLE_NAME Helper$suffix.app"
    rsync -a --delete "$HELPERS_BUILD/Release/$helper/" "$DESTINATION/$helper/"
done

# Signing: the framework's libraries, the framework, then each helper with what its processes need (V8's JIT in pages
# and the GPU process). Without a signing identity (CODE_SIGNING_ALLOWED=NO), Xcode signs nothing: nor does this.
if [ "${CODE_SIGNING_ALLOWED:-YES}" != "YES" ]; then
    exit 0
fi
IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:--}"
[ -n "$IDENTITY" ] || IDENTITY="-"
ENTITLEMENTS="$ROOT/Packages/MatchaEngineCEF/Helper/Entitlements"
# Hardened, as notarization wants; not when signed ad hoc: without a team, a hardened helper couldn't load CEF.
OPTIONS=(--options runtime --timestamp=none)
if [ "$IDENTITY" = "-" ]; then
    OPTIONS=(--timestamp=none)
elif [[ "${OTHER_CODE_SIGN_FLAGS:-}" == *--timestamp* && "${OTHER_CODE_SIGN_FLAGS:-}" != *--timestamp=none* ]]; then
    # An image to distribute (scripts/package.sh): notarization wants Apple's timestamp too.
    OPTIONS=(--options runtime --timestamp)
fi
sign() {
    codesign --force --sign "$IDENTITY" "${OPTIONS[@]}" "$@" >/dev/null
}
find "$DESTINATION/$FRAMEWORK/Versions/A/Libraries" -name '*.dylib' -print0 | while IFS= read -r -d '' library; do
    sign "$library"
done
sign "$DESTINATION/$FRAMEWORK"
for suffix in "${SUFFIXES[@]}"; do
    kind="${suffix# (}"
    kind="${kind%)}"
    entitlements="$ENTITLEMENTS/helper${kind:+-$(echo "$kind" | tr '[:upper:]' '[:lower:]')}.entitlements"
    sign --entitlements "$entitlements" "$DESTINATION/$EXECUTABLE_NAME Helper$suffix.app"
done
