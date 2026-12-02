import MatchaCore

/// WebKit's side of the app's scripts' bridge (`PageScriptBridge`, task 15.0): `window.__matcha`, on top of the
/// message handlers WebKit gives each world of the app. Put before each script and function body of an app's world:
/// defined once per world and document, then the same object.
public nonisolated enum WebKitScriptBridge {
    public static let source = """
    if (!Object.prototype.hasOwnProperty.call(window, '\(PageScriptBridge.name)')) {
        const handlers = window.webkit?.messageHandlers;
        Object.defineProperty(window, '\(PageScriptBridge.name)', {
            value: Object.freeze({
                recipient(name) {
                    const handler = handlers?.[name];
                    if (!handler) {
                        return null;
                    }
                    return Object.freeze({
                        post(message) {
                            handler.postMessage(message)?.catch?.(() => {});
                        },
                        request(message) {
                            return Promise.resolve(handler.postMessage(message));
                        },
                    });
                },
            }),
        });
    }

    """

    /// `source` placed before `script`, for an app's world.
    public static func prefixed(_ script: String) -> String {
        source + script
    }
}
