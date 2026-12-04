#!/bin/bash
# Builds and runs the CEF prototype (task 15.1): CEF's minimal binary distribution in build/cef (downloaded and checked
# once), the prototype built by CMake and Xcode in build/cef/proto, then run; its results are printed.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VERSION="158.0.6+g23f1736+chromium-158.0.8127.89"
NAME="cef_binary_${VERSION}_macosarm64_minimal"
SHA1="63faae7ccd6a497430c06d26b17c4cac20dca387"
CEF_DIR="$ROOT/build/cef"

command -v cmake >/dev/null || { echo "cmake is missing: brew install cmake" >&2; exit 1; }
mkdir -p "$CEF_DIR"
if [ ! -d "$CEF_DIR/$NAME" ]; then
    archive="$CEF_DIR/cef.tar.bz2"
    curl -fsSL -o "$archive" "https://cef-builds.spotifycdn.com/${NAME//+/%2B}.tar.bz2"
    echo "$SHA1  $archive" | shasum -a 1 -c -
    tar -xjf "$archive" -C "$CEF_DIR"
    rm "$archive"
fi

cmake -S "$ROOT/prototypes/cef" -B "$CEF_DIR/proto" -G Xcode -DCEF_ROOT="$CEF_DIR/$NAME" -DUSE_SANDBOX=OFF >"$CEF_DIR/proto-cmake.log"
cmake --build "$CEF_DIR/proto" --config Release --target matchaproto >"$CEF_DIR/proto-build.log" 2>&1 \
    || { grep -E "error:|BUILD FAILED" "$CEF_DIR/proto-build.log" >&2; exit 1; }
# The test pages: localhost and 127.0.0.1 are two sites, so the second one's frame gets a process of its own.
python3 -I -m http.server 8765 --bind :: --directory "$ROOT/prototypes/cef/site" >/dev/null 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 1
curl -fsS -o /dev/null http://localhost:8765/main.html && curl -fsS -o /dev/null http://127.0.0.1:8765/other.html \
    || { echo "test server unreachable" >&2; exit 1; }
log="$CEF_DIR/proto-run.log"
"$CEF_DIR/proto/Release/matchaproto.app/Contents/MacOS/matchaproto" "$@" >"$log" 2>/dev/null &
pid=$!
# The run ends itself after 12 seconds; never wait longer than 40.
for _ in $(seq 40); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
kill "$pid" 2>/dev/null || true
grep -E '^(PROTO|RESULT)' "$log"
