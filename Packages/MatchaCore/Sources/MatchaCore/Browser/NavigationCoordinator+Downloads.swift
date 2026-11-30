import Foundation
import OSLog

/// Downloads a page starts on its own (audit W7): a second download, or one from a frame inside the page, waits for the
/// user's answer in the page's banner (“Don't Allow”, “Allow”, “Always Allow” for the website), unless it follows a
/// real click (`DownloadConsentPolicy`). Meanwhile the engine waits for the decision; the downloads that come in the
/// meantime wait for the same answer. A new document or a closed page declines them.
public extension NavigationCoordinator {
    /// A real click on a link or a form button (a script's click has no mouse button).
    func recordClick(_ action: PageNavigationAction, in page: any BrowserPage) {
        guard [.linkActivated, .formSubmitted].contains(action.kind), action.mouseButtons != 0 else {
            return
        }
        tab(of: page)?.pageDownloads.userDidClick(at: now())
    }

    /// `decide` gets true if the download goes ahead, at once or once the user has answered. `origin` is the website
    /// asking: the banner names it, “Always Allow” is remembered for it (review WB1).
    func startDownload(in webPage: any BrowserPage, isSubframe: Bool, origin: SiteOrigin?, decide: @escaping @MainActor (Bool) -> Void) {
        guard let page = tab(of: webPage) else {
            decide(true)
            return
        }
        let downloads = page.pageDownloads
        let scope = tabHost?.sitePermissions(for: page)
        let isAllowedForSite = origin.map { scope?.isAllowed(.downloadFiles, origin: $0) == true } ?? false
        let needsConsent = DownloadConsentPolicy.needsConsent(
            isAllowed: downloads.isAllowed || isAllowedForSite,
            lastClick: downloads.lastClick,
            now: now(),
            isSubframe: isSubframe,
            earlierDownloads: downloads.started,
        )
        guard needsConsent else {
            downloads.didStart()
            decide(true)
            return
        }
        let isFirstWaiting = !downloads.isWaiting
        downloads.hold { allowed in
            if allowed {
                downloads.didStart()
            }
            decide(allowed)
        }
        guard isFirstWaiting else {
            Logger.downloads.info("Download waiting with the previous ones")
            return
        }
        Logger.downloads.info("Download without a click: waiting in the banner")
        page.permissionPrompts.enqueue(SiteActionRequest(
            action: .downloadFiles,
            origin: origin,
            scope: scope,
            perform: { downloads.release(allowing: true) },
            decline: { downloads.release(allowing: false) },
        ))
    }
}
