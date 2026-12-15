// swift-tools-version: 6.2
// The core of Matcha (task 14.10): MatchaCore and MatchaShared without WebKit or AppKit, WebKit's adapter
// (MatchaEngineWebKit, with its Mac side) and the Mac's platform pieces (MatchaMac). The app links all four; the core's
// tests run on the fake engine, without the app.
import PackageDescription

/// The app's settings (Swift 6, main actor by default, approachable concurrency), for every target.
let settings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

/// The tests' settings, as the app's test target: no main actor by default (fixtures are read off it).
let testSettings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "MatchaCore",
    defaultLocalization: "en",
    platforms: [.macOS("15.4"), .iOS("18.4")],
    products: [
        // One dynamic library for the app and its tests: its modules share one copy of each type (in separate
        // dynamic libraries, each would carry its own copy of MatchaCore).
        .library(
            name: "MatchaKit",
            type: .dynamic,
            targets: ["MatchaCore", "MatchaShared", "MatchaEngineWebKit", "MatchaMac"],
        ),
        // Never linked: the modules of every platform (no WebKit, no AppKit), which `check.sh` builds for iOS.
        .library(name: "MatchaPortable", targets: ["MatchaCore", "MatchaShared"]),
    ],
    targets: [
        .target(
            name: "MatchaCore",
            resources: [
                .process("Resources/Localizable.xcstrings"),
                .copy("Resources/NoteEditor"),
                .copy("Resources/Blocklists"),
                .copy("Resources/PublicSuffix"),
                .copy("Resources/Wordlists"),
                .copy("Resources/Scriptlets"),
            ],
            swiftSettings: settings,
        ),
        .target(
            name: "MatchaShared",
            dependencies: ["MatchaCore"],
            resources: [.process("Resources/Localizable.xcstrings")],
            swiftSettings: settings,
        ),
        .target(
            name: "MatchaMac",
            dependencies: ["MatchaCore"],
            swiftSettings: settings,
        ),
        .target(
            name: "MatchaEngineWebKit",
            dependencies: ["MatchaCore", "MatchaMac"],
            resources: [.process("Resources/Localizable.xcstrings")],
            swiftSettings: settings,
        ),
        .target(
            name: "MatchaTestSupport",
            dependencies: ["MatchaCore", "MatchaShared"],
            // The files of MatchaTests/Support (a link: Xcode compiles them in MatchaTests), shared with the core's tests.
            swiftSettings: testSettings,
        ),
        .testTarget(
            name: "MatchaCoreTests",
            dependencies: ["MatchaCore", "MatchaShared", "MatchaTestSupport"],
            swiftSettings: testSettings,
        ),
    ],
    swiftLanguageModes: [.v6],
)
