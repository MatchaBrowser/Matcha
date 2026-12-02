/// The app's scripts in the pages of its tabs, whatever the engine: sound (task 5.10), notifications, the translation's
/// recipient (task 9.2) and the vault's filling (`VAULT.md` § 8). Each engine hooks them onto the scripts of every
/// configuration it makes for the tabs (once per configuration: a recipient's name is taken once). An engine without
/// worlds of the app's own gets none of them: they would be within the page's reach (WB2).
public enum TabPageScripts {
    public static func install(in scripts: any PageScriptInstalling, capabilities: BrowserEngineCapabilities) {
        guard capabilities.isolatedWorlds else {
            return
        }
        PageAudioScript.install(in: scripts)
        PageNotificationScript.install(in: scripts)
        PageTranslationScript.install(in: scripts)
        VaultFillScript.install(in: scripts)
    }
}
