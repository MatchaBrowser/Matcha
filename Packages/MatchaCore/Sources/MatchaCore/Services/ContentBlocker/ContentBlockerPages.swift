import Foundation

/// Pages tracked by the blocker (task 6.2), by their scripts: each page has its own (`BrowserPageConfiguration.forNewTab`),
/// which lets lists be added or removed page by page. For each one: its page (reloaded when its website's exception
/// changes), its session (`ContentBlockerScope`), the website of its main document, and whether the lists are added to
/// it. Weak references: a closed page drops out on its own.
@MainActor
public struct ContentBlockerPages {
    public struct Page {
        public fileprivate(set) weak var scripts: (any PageScriptInstalling)?
        public fileprivate(set) weak var page: (any BrowserPage)?
        public fileprivate(set) weak var scope: ContentBlockerScope?
        public fileprivate(set) var site: String?
        public fileprivate(set) var hasLists = false

        public init(
            scripts: (any PageScriptInstalling)? = nil,
            page: (any BrowserPage)? = nil,
            scope: ContentBlockerScope? = nil,
            site: String? = nil,
            hasLists: Bool = false,
        ) {
            self.scripts = scripts
            self.page = page
            self.scope = scope
            self.site = site
            self.hasLists = hasLists
        }
    }

    private var pages: [ObjectIdentifier: Page] = [:]

    /// Tracked pages that are still open.
    public var count: Int {
        pages.values.count { $0.scripts != nil }
    }

    public func isTracked(_ page: any BrowserPage) -> Bool {
        pages[ObjectIdentifier(page.pageScripts)]?.scripts === page.pageScripts
    }

    /// True if the lists are on the page of `scripts`.
    public func hasLists(_ scripts: any PageScriptInstalling) -> Bool {
        pages[ObjectIdentifier(scripts)].map { $0.scripts === scripts && $0.hasLists } ?? false
    }

    /// Tracks (or updates) `page`, which is about to show a document from `site`; returns its key.
    public mutating func track(_ page: any BrowserPage, site: String?, scope: ContentBlockerScope?) -> ObjectIdentifier {
        let scripts = page.pageScripts
        let key = ObjectIdentifier(scripts)
        // A key can be reused by new scripts at the same address: the old page is then forgotten.
        var tracked = pages[key].flatMap { $0.scripts === scripts ? $0 : nil } ?? Page(scripts: scripts)
        tracked.page = page
        tracked.scope = scope
        tracked.site = site
        pages[key] = tracked
        return key
    }

    /// Adds or removes `lists` on each page (or only the one for `key`) according to `blocks`; returns the pages that
    /// changed. Closed pages are forgotten along the way.
    @discardableResult
    public mutating func apply(_ lists: [any CompiledContentRules], only key: ObjectIdentifier? = nil, blocks: (Page) -> Bool) -> [Page] {
        pages = pages.filter { $0.value.scripts != nil }
        var changed: [Page] = []
        for (pageKey, var page) in pages where key == nil || key == pageKey {
            guard let scripts = page.scripts else {
                continue
            }
            let shouldBlock = blocks(page)
            guard shouldBlock != page.hasLists else {
                continue
            }
            if shouldBlock {
                lists.forEach(scripts.addContentRules)
            } else {
                lists.forEach(scripts.removeContentRules)
            }
            page.hasLists = shouldBlock
            pages[pageKey] = page
            changed.append(page)
        }
        return changed
    }
}
