import Foundation

/// The script of the vault's filling (`VAULT.md` § 8.3), in a content world of its own that the page doesn't see: it
/// tells the app which frames have a login form (`formsSource`), and which login was sent, to offer saving it
/// (`captureSource`), and which login field the user just reached, for the native list under it (`suggestSource`); it
/// fills only when the app calls it, for one frame, after checking again that the frame's origin is the one expected
/// (`fillSource`). It never fills by itself.
@MainActor
public enum VaultFillScript {
    public static let world = ScriptWorld(name: "MatchaVaultFill")
    public static let handlerName = "matchaVault"

    /// Whether the pages talk to the filling: not while the vault is turned off on this Mac (`VaultService.isEnabled`).
    public private(set) static var isEnabled = true

    public static func install(in scripts: any PageScriptInstalling) {
        scripts.install(PageScript(source: source, injection: .documentEnd, mainFrameOnly: false, world: .app(world)))
        if isEnabled {
            scripts.receiveMessages(named: handlerName, in: world, with: VaultFillMessageHandler())
        }
    }

    /// Connects or disconnects a page's scripts: without its handler, the script stops as soon as it starts, from the
    /// page's next load; a page already loaded can no longer post anything.
    public static func setEnabled(_ enabled: Bool, in scripts: any PageScriptInstalling) {
        scripts.stopReceivingMessages(named: handlerName, in: world)
        if enabled {
            scripts.receiveMessages(named: handlerName, in: world, with: VaultFillMessageHandler())
        }
    }

    /// For every page: those made from now on, and those of `pages`.
    public static func setEnabled(_ enabled: Bool, in pages: [any PageScriptInstalling]) {
        isEnabled = enabled
        for scripts in pages {
            setEnabled(enabled, in: scripts)
        }
    }

    /// Fills a login in the frame; `expected` is the origin Matcha checked (`scheme://host[:port]`).
    public static let fillBody = "return window.__matchaVaultFill?.(username, password, expected) ?? false;"
    /// Fills a one-time code in the frame.
    public static let fillCodeBody = "return window.__matchaVaultFillCode?.(code, expected) ?? false;"
    /// Fills a new password (sign-up, change of password): its fields, and their confirmation.
    public static let fillNewBody = "return window.__matchaVaultFillNew?.(password, expected) ?? false;"

    /// The whole script: its parts share the scope of one function, run once per frame.
    public static let source = "(() => {\n" + formsSource + captureSource + suggestSource + fillSource + "})();\n"
}
