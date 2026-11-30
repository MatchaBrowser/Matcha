public extension BrowserTab {
    /// A new page for the tab (`makePageIfNeeded`): its configuration, delegate, script recipients, zoom and sound.
    func newPage() -> any BrowserPage {
        let page = pageConfiguration.makePage()
        page.attach(delegate)
        page.scriptRecipients.notifications = delegate
        page.scriptRecipients.vaultForms = vaultForms
        vaultForms.isPrivate = !pageConfiguration.profile.isPersistent
        page.zoom = pageZoom
        page.scriptRecipients.audio = audio
        return page
    }
}
