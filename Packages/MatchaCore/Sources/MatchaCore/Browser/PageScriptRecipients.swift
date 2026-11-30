/// Who receives the messages of the app's scripts in a page (`ScriptablePage`): set by its tab, held weakly.
public final class PageScriptRecipients {
    public init() {}

    /// Sound of the tab (task 5.10); nil once the page is released by its tab.
    public weak var audio: PageAudio?
    /// Translation of the page while it is translated (task 9.2); set and cleared by the translation itself.
    public weak var translation: PageTranslation?
    /// The tab's navigation delegate, for the notification script (review CO1).
    public weak var notifications: (any PageNotificationReceiving)?
    /// The tab's forms, for the vault's script (`VAULT.md` § 8).
    public weak var vaultForms: (any VaultFormReceiving)?
}
