#!/bin/bash
# Downloads CEF's minimal binary distribution for the Mac (Apple silicon) into build/cef once, checks its SHA-1, and
# prints its folder. The version is the one whose headers and wrapper are in Packages/MatchaEngineCEF (cef/): both
# must match, which is checked here.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="158.0.6+g23f1736+chromium-158.0.8127.89"
NAME="cef_binary_${VERSION}_macosarm64_minimal"
SHA1="63faae7ccd6a497430c06d26b17c4cac20dca387"
CEF_DIR="$ROOT/build/cef"
HEADERS="$ROOT/Packages/MatchaEngineCEF/Sources/CEFBridge/cef/include/cef_version.h"

grep -q "#define CEF_VERSION \"$VERSION\"" "$HEADERS" || {
    echo "error: CEF $VERSION doesn't match the headers in Packages/MatchaEngineCEF" >&2
    exit 1
}
if [ ! -d "$CEF_DIR/$NAME" ]; then
    mkdir -p "$CEF_DIR"
    archive="$CEF_DIR/cef.tar.bz2"
    echo "Downloading CEF ${VERSION}…" >&2
    curl -fsSL -o "$archive" "https://cef-builds.spotifycdn.com/${NAME//+/%2B}.tar.bz2"
    echo "$SHA1  $archive" | shasum -a 1 -c - >&2
    tar -xjf "$archive" -C "$CEF_DIR"
    rm "$archive"
fi
echo "$CEF_DIR/$NAME"
