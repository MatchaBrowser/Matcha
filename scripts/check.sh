#!/bin/bash
# Every check a task must pass (CLAUDE.md, audit C7), in one command: formatting, lint, Debug build without any
# warning, translations, the scripts' tests, unit tests (their targets without warning either). Run locally before
# each commit, and by GitHub Actions on each push (.github/workflows/check.yml). The Chromium version too (task 15.8).
#
#   scripts/check.sh            checks everything, changes nothing
#   scripts/check.sh --fix      formats the code first (swiftformat), then checks
#
# Needs SwiftFormat and SwiftLint (brew install swiftformat swiftlint). Extra xcodebuild settings can be given in
# MATCHA_XCODEBUILD_FLAGS (GitHub Actions: no signing team on its machines), and options of the unit tests alone in
# MATCHA_TEST_FLAGS: one test at a time by default (review TS1: in parallel, the WebKit tests share the main thread and
# their waits run out; in series, about 70 s on a Mac); MATCHA_TEST_FLAGS="-parallel-testing-enabled YES" to try
# them in parallel. MATCHA_CHECK_RELEASE=1 also builds the Release configuration (GitHub Actions, review DI4).
set -euo pipefail

cd "$(dirname "$0")/.."

FIX=false
[[ "${1:-}" == "--fix" ]] && FIX=true

# Word splitting wanted: several settings in one variable.
# shellcheck disable=SC2206
FLAGS=(${MATCHA_XCODEBUILD_FLAGS:-})
# shellcheck disable=SC2206
TEST_FLAGS=(${MATCHA_TEST_FLAGS:--parallel-testing-enabled NO})
DESTINATION="platform=macOS,arch=arm64"
LOGS="build/check"
mkdir -p "$LOGS"

step() {
    printf '\n▸ %s\n' "$1"
}

# Warnings of the log $1, as the compiler and the tools write them (never a line the tests print), except the App
# Intents metadata step's (a framework the app doesn't use: not ours). The files they name are touched: an incremental
# build doesn't compile them again, and would not show them a second time (review DI9). Xcode can't make them errors
# on the command line: it builds the packages with `-suppress-warnings`.
warnings_of() {
    local found
    found=$(grep -E "^(/[^ ]*: |[a-z]+: )?warning: " "$1" | grep -v "appintents" | sort -u || true)
    [[ -z "$found" ]] && return 1
    echo "$found"
    grep -oE "^/[^:]+\.swift" <<< "$found" | sort -u | while IFS= read -r file; do
        [[ "$file" == "$PWD/"* && -f "$file" ]] && touch "$file"
    done
    return 0
}

# Why the unit tests failed. When the host app crashes or quits, every unfinished test fails: its crash comes first,
# then each failed test with its message, read from the test results (the log's format depends on parallel or serial
# runs). `awk` rather than `head`: it reads to the end, so that `grep` never writes into a closed pipe.
report_test_failures() {
    local log="$LOGS/tests.log"
    grep -E "error:" "$log" | grep -v "appintents" | sort -u | awk 'NR <= 20' || true
    grep -E "encountered an error|Crash: |unexpected exit|exited with code|Fatal error:" "$log" | sort -u | awk 'NR <= 20' || true
    report_crashes
    local result
    result=$(find build/Logs/Test -maxdepth 1 -name '*.xcresult' -newer "$LOGS/tests-started" 2>/dev/null | sort | awk 'END { print }' || true)
    [[ -z "$result" ]] && return 0
    xcrun xcresulttool get test-results summary --path "$result" 2>/dev/null | python3 -c '
import json, sys

try:
    summary = json.load(sys.stdin)
except ValueError:
    sys.exit("  (résultats des tests illisibles)")
failures = summary.get("testFailures", [])
for failure in failures[:40]:
    name = failure.get("testIdentifierString") or failure.get("testName", "?")
    text = " ".join(failure.get("failureText", "").split())
    print(f"✘ {name} : {text[:400]}")
passed, total = summary.get("passedTests"), summary.get("totalTestCount")
print(f"  … {len(failures)} échecs ; {passed} tests passés sur {total}")
' || true
}

# Exception and first frames of the crashed thread of each Matcha crash report written during the tests (macOS keeps
# them in ~/Library/Logs/DiagnosticReports, as JSON after a header line).
report_crashes() {
    local reports
    reports=$(find "$HOME/Library/Logs/DiagnosticReports" -name 'Matcha*.ips' -newer "$LOGS/tests-started" 2>/dev/null || true)
    [[ -z "$reports" ]] && return 0
    mkdir -p "$LOGS/crashes"
    while IFS= read -r report; do
        cp "$report" "$LOGS/crashes/"
        echo "Plantage de Matcha : $report"
        python3 - "$report" <<'EOF' || true
import json, sys

body = json.loads(open(sys.argv[1]).read().split("\n", 1)[1])
exception = body.get("exception", {})
print("  ", exception.get("type"), exception.get("signal"), exception.get("subtype", ""))
for messages in (body.get("asi") or {}).values():
    for message in messages:
        print("  ", message.strip())
images = body.get("usedImages", [])
thread = body["threads"][body["faultingThread"]]
for frame in thread["frames"][:20]:
    image = images[frame["imageIndex"]].get("name", "?") if frame.get("imageIndex") is not None else "?"
    place = f" ({frame['sourceFile']}:{frame.get('sourceLine')})" if frame.get("sourceFile") else ""
    print(f"     {image}  {frame.get('symbol', '?')}{place}")
EOF
    done <<< "$reports"
}

step "Mise en forme (SwiftFormat)"
if $FIX; then
    swiftformat .
else
    swiftformat --lint .
fi

step "Style (SwiftLint, avertissements compris)"
swiftlint --strict --quiet

step "Compilation Debug, sans avertissement"
xcodebuild -project Matcha.xcodeproj -scheme Matcha -configuration Debug -destination "$DESTINATION" \
    -derivedDataPath build ${FLAGS[@]+"${FLAGS[@]}"} build > "$LOGS/build.log" 2>&1 || {
    grep -E "error:" "$LOGS/build.log" | sort -u || tail -30 "$LOGS/build.log"
    echo "✗ compilation en échec (journal : $LOGS/build.log)"
    exit 1
}
if warnings_of "$LOGS/build.log"; then
    echo "✗ avertissements de compilation (journal : $LOGS/build.log)"
    exit 1
fi
echo "✓ compilation sans avertissement"

if [[ "${MATCHA_CHECK_RELEASE:-}" == 1 ]]; then
    step "Compilation Release, sans avertissement"
    # The configuration of the published images: whole module, without the code of `#if DEBUG`.
    xcodebuild -project Matcha.xcodeproj -scheme Matcha -configuration Release -destination "$DESTINATION" \
        -derivedDataPath build ${FLAGS[@]+"${FLAGS[@]}"} build > "$LOGS/release.log" 2>&1 || {
        grep -E "error:" "$LOGS/release.log" | sort -u || tail -30 "$LOGS/release.log"
        echo "✗ compilation Release en échec (journal : $LOGS/release.log)"
        exit 1
    }
    if warnings_of "$LOGS/release.log"; then
        echo "✗ avertissements de la compilation Release (journal : $LOGS/release.log)"
        exit 1
    fi
    echo "✓ compilation Release sans avertissement"
fi

step "Traductions"
# The Debug build made above: left to itself, the script would read the configuration whose file list is the newest,
# possibly the Release of an earlier run (Xcode only writes that list again when files are added or removed).
CONFIGURATION=Debug scripts/check-localizations.sh

step "Scripts"
python3 -I scripts/test-appcast.py
echo "✓ flux des mises à jour (appcast.py)"
python3 -I scripts/test-perf.py
echo "✓ mesure de la consommation (perf.py)"
# The notes editor's files are those scripts/build-note-editor.sh made: never edited by hand (task 12.2).
shasum -a 256 --check --quiet scripts/note-editor/note-editor.sha256 || {
    echo "✗ fichiers de l'éditeur des notes modifiés à la main : relancer scripts/build-note-editor.sh"
    exit 1
}
echo "✓ éditeur des notes (empreintes de build-note-editor.sh)"

step "Paquet MatchaCore : compilation sans avertissement (Mac, iPhone), tests sans l'app"
# The core and Shared/ compile without WebKit nor AppKit (task 14.10): for iOS too; their tests run on the fake engine.
(
    cd Packages/MatchaCore
    swift build --build-tests > "../../$LOGS/package.log" 2>&1 || {
        grep -E "error:" "../../$LOGS/package.log" | sort -u
        echo "✗ compilation du paquet en échec (journal : $LOGS/package.log)"
        exit 1
    }
    if grep -E "^/[^ ]*: warning: " "../../$LOGS/package.log" | sort -u | grep .; then
        echo "✗ avertissements dans le paquet (journal : $LOGS/package.log)"
        exit 1
    fi
    xcodebuild -scheme MatchaPortable -destination "generic/platform=iOS" -derivedDataPath ../../build/package-ios \
        build > "../../$LOGS/package-ios.log" 2>&1 || {
        grep -E "error:" "../../$LOGS/package-ios.log" | sort -u
        echo "✗ le cœur ne compile pas pour iOS (journal : $LOGS/package-ios.log)"
        exit 1
    }
    swift test --skip-build > "../../$LOGS/package-tests.log" 2>&1 || {
        grep -E "✘|error:" "../../$LOGS/package-tests.log" | sort -u | awk 'NR <= 40'
        echo "✗ tests du paquet en échec (journal : $LOGS/package-tests.log)"
        exit 1
    }
)
echo "✓ paquet MatchaCore (Mac et iPhone, tests sur le faux moteur)"

step "Tests unitaires"
# The tests run in Matcha's own container (same app identifier): the temporary files they leave there are emptied
# first (review TS3), unless Matcha runs (its downloads and installations in progress use them).
CONTAINER="$HOME/Library/Containers/com.matchabrowser.matcha/Data"
if [[ -d "$CONTAINER/tmp" ]] && ! pgrep -x Matcha > /dev/null; then
    find "$CONTAINER/tmp" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
fi
# Settings suites of the tests left by a test that stopped early (each one erases its own, `TestDefaults`); never
# Matcha's own settings (`com.matchabrowser.matcha.plist`).
if [[ -d "$CONTAINER/Library/Preferences" ]]; then
    find "$CONTAINER/Library/Preferences" -maxdepth 1 -name '*Tests*.plist' -delete
fi
# Crash reports and test results written from now on are this run's (`report_test_failures`).
touch "$LOGS/tests-started"
xcodebuild -project Matcha.xcodeproj -scheme Matcha -destination "$DESTINATION" -derivedDataPath build \
    ${FLAGS[@]+"${FLAGS[@]}"} ${TEST_FLAGS[@]+"${TEST_FLAGS[@]}"} test -only-testing:MatchaTests > "$LOGS/tests.log" 2>&1 || {
    report_test_failures
    echo "✗ tests en échec (journal : $LOGS/tests.log ; détail : xcrun xcresulttool, build/Logs/Test)"
    exit 1
}
# The test targets are compiled by this step only (review DI9).
if warnings_of "$LOGS/tests.log"; then
    echo "✗ avertissements dans les cibles de tests (journal : $LOGS/tests.log)"
    exit 1
fi
echo "✓ tests unitaires"

step "Version Chromium : compilation sans avertissement, tests du moteur"
# CEF is downloaded into build/cef the first time (scripts/fetch-cef.sh); its helpers need cmake.
command -v cmake > /dev/null || {
    echo "✗ cmake manque (brew install cmake)"
    exit 1
}
xcodebuild -project Matcha.xcodeproj -scheme "Matcha Chromium" -configuration Debug -destination "$DESTINATION" \
    -derivedDataPath build ${FLAGS[@]+"${FLAGS[@]}"} build > "$LOGS/chromium.log" 2>&1 || {
    grep -E "error:" "$LOGS/chromium.log" | sort -u || tail -30 "$LOGS/chromium.log"
    echo "✗ compilation de la version Chromium en échec (journal : $LOGS/chromium.log)"
    exit 1
}
if warnings_of "$LOGS/chromium.log"; then
    echo "✗ avertissements dans la version Chromium (journal : $LOGS/chromium.log)"
    exit 1
fi
scripts/test-cef.sh > "$LOGS/chromium-tests.log" 2>&1 || {
    grep -E "✘|error:|Fatal error|Segmentation" "$LOGS/chromium-tests.log" | sort -u | awk 'NR <= 40' || true
    echo "✗ tests de la version Chromium en échec (journal : $LOGS/chromium-tests.log)"
    exit 1
}
if grep -E "/Packages/.*warning: " "$LOGS/chromium-tests.log" | sort -u | grep .; then
    echo "✗ avertissements dans les tests de la version Chromium (journal : $LOGS/chromium-tests.log)"
    exit 1
fi
echo "✓ version Chromium (contrat du moteur, profils, bloqueur)"

printf '\n✓ Tout est en ordre.\n'
