import Foundation

/// What the context menu of a page asks of its events (`NavigationCoordinator`).
public protocol PageMenuDelegate: AnyObject {
    /// True if “Open Link in Peek” makes sense in `page`: a tab of the sidebar (not Peek, where a link already loads in
    /// place, nor a mini window or a sign-in window, which have no Peek).
    func pageMenuOffersPeek(in page: any BrowserPage) -> Bool
    /// Back, Forward, Save As…, Print…, Translate (or Show Original), View Page Source, chosen in the page menu of
    /// `page`.
    func pageMenu(perform command: PageCommand, in page: any BrowserPage)
    /// Translation of `page` (its language, whether it is translated), for “Translate to …”; nil: none.
    func pageMenuTranslation(in page: any BrowserPage) -> PageTranslation?
    /// “Translate to Another Language” › `language`, chosen in the page menu of `page`.
    func pageMenu(translateInto language: Locale.Language, in page: any BrowserPage)
}
