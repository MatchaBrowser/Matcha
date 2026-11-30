import Foundation
import Observation

/// The blocker as seen from a session (task 6.2): its pages tell it which document they are about to load, and its
/// site settings read or change a website's exception. The main session reads and writes the saved exceptions; a
/// private window (or a test store) reads them, but its changes stay in memory and go away with it: nothing visited
/// there is written.
@MainActor
@Observable
public final class ContentBlockerScope {
    @ObservationIgnored public let service: ContentBlockerService
    /// False: exception changes stay in this session (`overrides`).
    @ObservationIgnored public let savesExceptions: Bool
    /// Exceptions changed in this session without being saved: website → exception (true) or blocking (false).
    private var overrides: [String: Bool] = [:]

    public init(service: ContentBlockerService, savesExceptions: Bool) {
        self.service = service
        self.savesExceptions = savesExceptions
    }

    /// True if the blocker is turned off on `site` for the pages of this session.
    public func isExcepted(site: String) -> Bool {
        overrides[site] ?? service.exceptions.contains(site)
    }

    /// Blocks (or not) on `site`; the open pages of that website in the affected sessions reload.
    public func setBlocks(_ blocks: Bool, onSite site: String) {
        guard let site = ContentBlockerExceptions.normalized(site), isExcepted(site: site) == blocks else {
            return
        }
        if savesExceptions {
            service.setException(!blocks, forSite: site)
        } else {
            overrides[site] = !blocks
            service.exceptionsDidChange(forSite: site)
        }
    }

    /// The main document of `page` is about to be `url` (navigation allowed, before it loads; or document shown):
    /// the lists are added to it or removed from it according to its website.
    public func prepare(_ page: any BrowserPage, for url: URL?) {
        service.prepare(page, for: url, scope: self)
    }
}
