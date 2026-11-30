import AppKit
import MatchaCore
import MatchaMac
import OSLog
import WebKit

/// Menu of a page (right-click outside a link, an image or selected text), as in Chrome: Back, Forward, Reload;
/// Save As…, Print…, “Translate to ‹language›” (“Show Original” on a translated page, task 9.3); View Page Source (and
/// “Inspect Element” with the developer tools). See `PageMenuPlan.pageLayout`.
public extension BrowserWebView {
    /// Rewrites `menu` if it is the menu of a page; false otherwise.
    func addPageCommands(to menu: NSMenu) -> Bool {
        let originals = menu.items
        let separators = Set(originals.indices.filter { originals[$0].isSeparatorItem })
        guard let layout = PageMenuPlan.pageLayout(for: originals.map { $0.identifier?.rawValue }, separators: separators) else {
            return false
        }
        // Menu icons (macOS 26 and later): only if WebKit puts some on its own items.
        let showsImages = originals.contains { $0.image != nil }
        menu.removeAllItems()
        for entry in layout {
            switch entry {
            case let .webKit(index):
                menu.addItem(originals[index])
            case .separator:
                menu.addItem(.separator())
            case .command(.translate):
                translationMenuItems(showsImage: showsImages).forEach(menu.addItem)
            case let .command(command):
                menu.addItem(menuItem(for: command, showsImage: showsImages))
            }
        }
        return true
    }

    func menuItem(for command: PageCommand, showsImage: Bool) -> NSMenuItem {
        let item = NSMenuItem(title: command.title, action: #selector(performPageCommand(_:)), keyEquivalent: "")
        item.identifier = NSUserInterfaceItemIdentifier(command.identifier)
        item.target = self
        item.representedObject = command.rawValue
        // WebKit does not let AppKit enable the items of its menu (`autoenablesItems` false).
        item.isEnabled = switch command {
        case .goBack: canGoBack
        case .goForward: canGoForward
        // The document on screen (its history entry), not a load that started (review TR1).
        case .saveAs, .print: backForwardList.currentItem?.url != nil
        case .viewSource: PageSource.viewerURL(for: backForwardList.currentItem?.url) != nil
        // Set by `translationMenuItems`.
        case .translate: false
        }
        if showsImage {
            item.image = NSImage(systemSymbolName: command.symbolName, accessibilityDescription: nil)
        }
        return item
    }

    @objc private func performPageCommand(_ sender: NSMenuItem) {
        guard let command = (sender.representedObject as? String).flatMap(PageCommand.init(rawValue:)) else {
            return
        }
        // Through the page, like the toolbar's buttons (review WB21): a failure shown, a page woken from sleep or after a
        // crash go back the same way. Without one, the view itself.
        if let delegate = pageMenuDelegate {
            delegate.pageMenu(perform: command, in: self)
        } else if command == .goBack {
            goBack()
        } else if command == .goForward {
            goForward()
        }
        Logger.browser.info("Page menu: \(command.rawValue, privacy: .public)")
    }
}

private extension PageCommand {
    var title: String {
        switch self {
        case .goBack: String(localized: "Back", bundle: .module)
        case .goForward: String(localized: "Forward", bundle: .module)
        case .saveAs:
            String(
                localized: "Save As…",
                bundle: .module,
                comment: "Context menu of a web page: saves it as a web archive or its source",
            )
        case .print: String(localized: "Print…", bundle: .module)
        case .translate: String(localized: "Translate Page", bundle: .module)
        case .viewSource:
            String(
                localized: "View Page Source",
                bundle: .module,
                comment: "Context menu of a web page: opens its source in a new tab",
            )
        }
    }

    var symbolName: String {
        switch self {
        case .goBack: "chevron.backward"
        case .goForward: "chevron.forward"
        case .saveAs: "square.and.arrow.down"
        case .print: "printer"
        case .translate: "translate"
        case .viewSource: "chevron.left.forwardslash.chevron.right"
        }
    }
}
