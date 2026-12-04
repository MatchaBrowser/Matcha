// swift-tools-version: 6.2
// Chromium through CEF (phase 15), for the Chromium version of the app only: its own package, since a second product of
// MatchaCore sharing its targets would give the app two copies of them. MatchaEngineCEF reaches MatchaCore through the
// one dynamic library the app links (MatchaKit); CEFBridge is the C++ layer, with CEF's headers and wrapper (CEF's
// binary distribution, BSD license, `cef/`), and the only code that sees CEF's types.
import PackageDescription

/// The app's settings (Swift 6, main actor by default, approachable concurrency), as in MatchaCore.
let settings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

/// The tests' settings, as the app's test target.
let testSettings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "MatchaEngineCEF",
    platforms: [.macOS("15.4")],
    products: [
        .library(name: "MatchaEngineCEF", targets: ["MatchaEngineCEF"]),
    ],
    dependencies: [
        .package(path: "../MatchaCore"),
    ],
    targets: [
        .target(
            name: "CEFBridge",
            exclude: ["cef/LICENSE.txt", "cef/README.txt"],
            cxxSettings: [
                .headerSearchPath("cef"),
                // CEF's wrapper calls the framework's functions through pointers filled when it is loaded
                // (`libcef_dll_dylib.cc`): nothing links the framework itself.
                .define("WRAPPING_CEF_SHARED"),
                // CEF's wrapper defines its templates' static members in other files, as CEF's own build expects.
                .unsafeFlags(["-Wno-undefined-var-template"]),
            ],
            linkerSettings: [.linkedFramework("AppKit")],
        ),
        .target(
            name: "MatchaEngineCEF",
            dependencies: ["CEFBridge", .product(name: "MatchaKit", package: "MatchaCore")],
            swiftSettings: settings,
        ),
        // The engine's tests (task 15.8): an app, since Chromium needs one, made and run by scripts/test-cef.sh. The engine
        // contract's tests and their helpers are MatchaTests' own (links).
        .executableTarget(
            name: "ContractApp",
            dependencies: ["CEFBridge", "MatchaEngineCEF", .product(name: "MatchaKit", package: "MatchaCore")],
            path: "Tests/ContractApp",
            swiftSettings: testSettings,
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])],
        ),
    ],
    swiftLanguageModes: [.v6],
    cxxLanguageStandard: .cxx20,
)
