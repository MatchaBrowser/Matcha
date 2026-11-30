import OSLog

/// The page's sound (task 5.10): speaker icon in the sidebar and one-click pause.
public extension BrowserTab {
    /// The page is playing sound (according to its audio script, `PageAudio`): speaker icon on its row, its split
    /// piece or its favorite tile; never put to sleep (task 5.6).
    var isPlayingAudio: Bool {
        audio.isPlaying
    }

    /// Click on the icon: pauses all of the page's media (`BrowserPage.pauseAllMedia`), then turns the icon off. The page
    /// (or the user, in the page) can resume playback: the icon comes back. Never called automatically.
    func pauseAudio() {
        guard let webPage else {
            return
        }
        Logger.browser.info("Page sound paused")
        let pageID = ObjectIdentifier(webPage)
        webPage.pauseAllMedia { [weak self] in
            // Page released or replaced in the meantime: its icon has already been turned off.
            guard let self, let current = self.webPage, ObjectIdentifier(current) == pageID else {
                return
            }
            audio.reset()
        }
    }
}
