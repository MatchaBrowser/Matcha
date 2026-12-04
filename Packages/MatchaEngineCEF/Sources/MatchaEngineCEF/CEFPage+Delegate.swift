import CEFBridge
import Foundation
import MatchaCore
import Security

/// What CEF reports about the page, on the main thread (CEF's UI thread).
extension CEFPage: MCEFBrowserDelegate {
    nonisolated func browserAddressDidChange(_ address: String?) {
        MainActor.assumeIsolated {
            // A document shown, or an address changed by the one displayed (`history.pushState`).
            url = address.flatMap(URL.init(string:))
            currentHistoryURL = url
            notify(.url)
        }
    }

    nonisolated func browserTitleDidChange(_ title: String?) {
        MainActor.assumeIsolated {
            self.title = title
            notify(.title)
        }
    }

    nonisolated func browserLoadingDidChange(_ isLoading: Bool, canGoBack: Bool, canGoForward: Bool) {
        MainActor.assumeIsolated {
            let finished = self.isLoading && !isLoading
            (self.isLoading, self.canGoBack, self.canGoForward) = (isLoading, canGoBack, canGoForward)
            notify(.isLoading, .canGoBack, .canGoForward)
            if finished {
                // A load that showed nothing (refused, failed, turned into a download).
                if url != currentHistoryURL {
                    url = currentHistoryURL
                    notify(.url)
                }
                // What the connection was is known once the document loaded (its subresources included).
                readSecurity()
                events?.pageDidFinish(self)
            }
        }
    }

    nonisolated func browserProgressDidChange(_ progress: Double) {
        MainActor.assumeIsolated {
            estimatedProgress = progress
            notify(.estimatedProgress)
        }
    }

    nonisolated func browserDidCommit(_ url: String) {
        MainActor.assumeIsolated {
            currentHistoryURL = URL(string: url)
            loginAttempts = [:]
            readSecurity()
            events?.pageDidCommit(self)
        }
    }

    nonisolated func browserMediaAccessDidChange(_ isCapturing: Bool) {
        MainActor.assumeIsolated {
            isCapturingMedia = isCapturing
        }
    }

    /// The displayed document's connection: encrypted throughout, and its certificates as the system's trust.
    private func readSecurity() {
        let security = view.displayedEntrySecurity
        hasOnlySecureContent = security.map { $0.isSecureConnection && !$0.hasInsecureContent } ?? false
        serverTrust = security.flatMap { CEFServerTrust.make(chain: $0.certificateChain, host: currentHistoryURL?.host()) }
        notify(.hasOnlySecureContent)
    }
}
