// Both versions of the app are built in the same folder, where the Chromium one would find the framework without
// linking it: `canImport` alone isn't enough.
#if canImport(Sparkle) && !MATCHA_CHROMIUM && !APP_STORE
    import Combine
    import MatchaCore
    import MatchaEngineWebKit
    import MatchaMac
    import MatchaShared
    import Observation
    import os
    import Sparkle

    /// Updates through Sparkle: feed, key and options are in `Config/Info.plist` (`SU…`), its windows are its own.
    @MainActor
    @Observable
    final class SparkleUpdater: AppUpdater {
        private(set) var canCheckForUpdates = false
        /// Saved by Sparkle in the app's settings; written only when the user changes it.
        var checksAutomatically: Bool {
            didSet {
                if controller.updater.automaticallyChecksForUpdates != checksAutomatically {
                    controller.updater.automaticallyChecksForUpdates = checksAutomatically
                }
            }
        }

        var isRelaunching: Bool {
            events.isRelaunching
        }

        @ObservationIgnored private let controller: SPUStandardUpdaterController
        /// Sparkle keeps its delegate weakly.
        @ObservationIgnored private let events = SparkleUpdaterEvents()
        @ObservationIgnored private var observations: Set<AnyCancellable> = []

        /// Starts the daily checks.
        init() {
            controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: events, userDriverDelegate: nil)
            checksAutomatically = controller.updater.automaticallyChecksForUpdates
            controller.updater.publisher(for: \.canCheckForUpdates)
                .sink { [weak self] canCheck in
                    MainActor.assumeIsolated { self?.canCheckForUpdates = canCheck }
                }
                .store(in: &observations)
        }

        func checkForUpdates() {
            controller.updater.checkForUpdates()
        }
    }

    /// What Sparkle tells the app.
    private final class SparkleUpdaterEvents: NSObject, SPUUpdaterDelegate {
        private(set) var isRelaunching = false

        func updaterWillRelaunchApplication(_: SPUUpdater) {
            isRelaunching = true
        }

        func updater(_: SPUUpdater, didFinishUpdateCycleFor _: SPUUpdateCheck, error: (any Error)?) {
            isRelaunching = false
            if let error = error as NSError? {
                Logger.updates.info("Update cycle ended: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
            }
        }
    }
#endif
