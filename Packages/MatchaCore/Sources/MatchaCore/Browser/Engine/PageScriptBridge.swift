/// How the app's scripts reach their recipients, the same on every engine (task 15.0): `window.__matcha`, which each
/// engine defines in every world of the app (`ScriptWorld`) before the app's scripts and function bodies run, and
/// never in the page's world (WB2).
///
/// `__matcha.recipient(name)` gives the recipient `name` hooked in this world (`PageScriptInstalling`), or null:
/// - `post(message)` sends a message without waiting (`PageScriptMessageHandler`);
/// - `request(message)` returns a promise that the answer settles and a refusal rejects (`PageScriptReplyingHandler`).
///
/// Messages are JSON-like values. A script never names an engine's own API (`window.webkit`, `chrome.webview`…).
public nonisolated enum PageScriptBridge {
    /// Property of `window`, in the app's worlds.
    public static let name = "__matcha"

    /// JavaScript expression: the recipient `recipient` of this world, or null (undefined without the bridge).
    public static func recipient(_ recipient: String) -> String {
        "window.\(name)?.recipient('\(recipient)')"
    }
}
