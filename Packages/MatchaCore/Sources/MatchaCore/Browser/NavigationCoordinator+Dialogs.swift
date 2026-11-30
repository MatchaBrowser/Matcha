import Foundation
import OSLog

/// JavaScript dialogs and files to send (audits K1 and K2): shown by `dialogs`, as sheets on the page's window, with
/// the website of the frame that asks. From a page's second dialog on, the user can stop the others until the next
/// document (Safari's defense against a page that loops on `alert`).
public extension NavigationCoordinator {
    func page(
        _ page: any BrowserPage,
        showDialog kind: PageDialog.Kind,
        message: String,
        from frame: PageFrame,
    ) async -> PageDialogAnswer? {
        guard let tab = tab(of: page), !tab.pageDialogs.isSuppressed else {
            return nil
        }
        let dialog = PageDialog(
            kind: kind,
            message: message,
            site: frame.origin.siteOrigin?.displayName,
            isFromEmbeddedFrame: !frame.isMainFrame,
            offersSuppression: tab.pageDialogs.shown > 0,
        )
        tab.pageDialogs.didShow()
        let answer = await tab.pageDialogs.present { [dialogs] in await dialogs.present(dialog, for: tab) }
        if answer?.suppressesFurther == true {
            tab.pageDialogs.suppress()
            Logger.browser.info("Page dialogs stopped by the user")
        }
        return answer
    }

    func page(
        _ page: any BrowserPage,
        chooseFilesAllowingMultiple multiple: Bool,
        directories: Bool,
        from _: PageFrame,
    ) async -> [URL]? {
        guard let tab = tab(of: page) else {
            return nil
        }
        return await tab.pageDialogs.present { [dialogs] in
            await dialogs.chooseFiles(allowsMultipleSelection: multiple, allowsDirectories: directories, for: tab)
        }
    }
}
