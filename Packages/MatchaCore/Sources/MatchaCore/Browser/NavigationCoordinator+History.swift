import Foundation

/// History (task 5.5): the visit is recorded at the end of loading (`pageDidFinish`, in the main file); a failed load
/// leaves none, and a changed address waiting to be recorded is forgotten. The address shown is the displayed page's
/// again (audit W4). The reload of a page woken from sleep (task 5.6) or whose process stopped (5.7) is also ended. The
/// blocker (task 6.2) returns to the state of the page still displayed.
public extension NavigationCoordinator {
    func page(_ page: any BrowserPage, didFailProvisionalNavigationWith error: any Error) {
        navigationDidFail(in: page)
        provisionalNavigationDidFail(in: page, error: error)
        // Why, in place of the page (audit K5).
        guard let tab = tab(of: page) else {
            return
        }
        let exceptions = tabHost?.sitePermissions(for: tab)?.store.certificateExceptions
        tab.provisionalLoadDidFail(error, certificateExceptions: exceptions)
    }

    func page(_ page: any BrowserPage, didFailNavigationWith _: any Error) {
        navigationDidFail(in: page)
    }

    private func navigationDidFail(in page: any BrowserPage) {
        guard let tab = tab(of: page) else {
            return
        }
        tab.history.navigationDidFail()
        tab.suspension.endRestoring()
        tab.crash.end()
        tab.documentDidChange()
    }
}
