import Foundation
import MatchaCore
import MatchaMac
import Observation
import WebKit

/// Extension buttons next to the address (task 6.5, audit C3): which ones to show, hiding or showing them, and the
/// action of a click (popover or the extension's `action.onClicked`).
@MainActor
@Observable
public final class ExtensionToolbar {
    /// Revision of each extension's action, by identifier, changed at each update (icon, title, badge): only that
    /// extension's buttons follow it (review EX18). WebKit's actions aren't observable.
    @ObservationIgnored private var actionRevisions: [String: ExtensionActionRevision] = [:]
    /// Changes when the buttons to show change (button hidden or shown, private windows).
    public private(set) var buttonsRevision = 0
    @ObservationIgnored private unowned let manager: ExtensionManager

    public init(manager: ExtensionManager) {
        self.manager = manager
    }

    /// Extensions whose button is displayed, by name: loaded, button not hidden; in a private window, only those that
    /// have access to it.
    public func buttonExtensions(isPrivate: Bool) -> [(identifier: String, context: WKWebExtensionContext)] {
        _ = buttonsRevision
        return manager.contexts
            .filter { showsButton($0.key) && (!isPrivate || $0.value.hasAccessToPrivateData) }
            .map { (identifier: $0.key, context: $0.value) }
            .sorted { Self.name(of: $0.context).localizedStandardCompare(Self.name(of: $1.context)) == .orderedAscending }
    }

    /// True if the button of extension `identifier` is displayed next to the address (yes by default).
    public func showsButton(_ identifier: String) -> Bool {
        manager.store.state(for: identifier)?.showsButton ?? true
    }

    /// Shows or hides the button of extension `identifier`; remembered. When hidden, the extension keeps acting on
    /// pages.
    public func setShowsButton(_ shows: Bool, identifier: String) {
        var state = manager.store.state(for: identifier) ?? ExtensionState()
        state.showsButton = shows ? nil : false
        manager.store.setState(state, for: identifier)
        buttonsDidChange()
    }

    /// Action of extension `identifier` for tab `tab` (icon, title, badge, popup), if it is loaded.
    public func action(of identifier: String, for tab: BrowserTab?) -> WKWebExtension.Action? {
        guard let context = manager.contexts[identifier] else {
            return nil
        }
        _ = revision(of: identifier).value
        return context.action(for: tab.flatMap { manager.host?.extensionTab(for: $0) })
    }

    private func revision(of identifier: String) -> ExtensionActionRevision {
        if let revision = actionRevisions[identifier] {
            return revision
        }
        let revision = ExtensionActionRevision()
        actionRevisions[identifier] = revision
        return revision
    }

    /// Click on the button of extension `identifier` for tab `tab`: its popover opens below the button, or the
    /// extension receives the click (`action.onClicked`); it then has access to the page (`activeTab`).
    public func performAction(of identifier: String, for tab: BrowserTab?) {
        guard let context = manager.contexts[identifier] else {
            return
        }
        // WebKit reads the targeted tab again: the state must be up to date.
        manager.host?.update(beforeLoading: false)
        let extensionTab = tab.flatMap { manager.host?.extensionTab(for: $0) }
        context.action(for: extensionTab)?.hasUnreadBadgeText = false
        context.performAction(for: extensionTab)
    }

    /// An action of `context` changed.
    public func actionDidUpdate(for context: WKWebExtensionContext) {
        if let identifier = manager.identifier(of: context) {
            revision(of: identifier).value &+= 1
        }
    }

    /// The buttons to show have changed.
    public func buttonsDidChange() {
        buttonsRevision &+= 1
    }

    /// Displayed name of an extension.
    public static func name(of context: WKWebExtensionContext) -> String {
        context.webExtension.displayShortName ?? context.webExtension.displayName ?? context.uniqueIdentifier
    }
}

/// Revision of one extension's action (`ExtensionToolbar`).
@MainActor
@Observable
public final class ExtensionActionRevision {
    public var value = 0
}
