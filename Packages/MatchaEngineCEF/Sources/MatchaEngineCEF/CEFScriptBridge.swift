import Foundation
import MatchaCore

/// CEF's side of the app's scripts' bridge (`PageScriptBridge`): `window.__matcha`, put before each script and function
/// body of an app's world. Messages wait until the app connects the world (`connect`) with a function that the DevTools
/// protocol exposes there only: the page can neither see nor call it (WB2). Each message says which frame sends it, as
/// read in the isolated world, where the page can't redefine anything (WB1), with a token drawn for each document.
nonisolated enum CEFScriptBridge {
    /// Object of the world through which the engine reaches the document it means, and no other.
    static let engineName = "__matchaEngine"

    /// `recipients`: those of this world; the others read as null.
    static func source(recipients: [String]) -> String {
        let names = recipients.map { "'\($0)'" }.joined(separator: ", ")
        return definition + "\nglobalThis.\(engineName).allow([\(names)]);\n"
    }

    /// Defined once per document, then the same.
    private static let definition = """
    if (!Object.prototype.hasOwnProperty.call(globalThis, '\(PageScriptBridge.name)')) {
        const token = Array.from(crypto.getRandomValues(new Uint32Array(4))).join('-');
        const pending = new Map();
        let names = new Set();
        let waiting = [];
        let binding = null;
        let last = 0;
        const wellFormed = (key, value) => (typeof value === 'string' ? value.toWellFormed() : value);
        const send = (name, id, body) => {
            const message = JSON.stringify({
                name, token, id, body, main: window.top === window, origin: self.origin, url: location.href,
            }, wellFormed);
            if (binding) {
                binding(message);
            } else if (waiting.length < 200) {
                waiting.push(message);
            }
        };
        Object.defineProperty(globalThis, '\(PageScriptBridge.name)', {
            value: Object.freeze({
                recipient(name) {
                    if (!names.has(name)) {
                        return null;
                    }
                    return Object.freeze({
                        post(message) {
                            send(name, 0, message);
                        },
                        request(message) {
                            return new Promise((resolve, reject) => {
                                const id = ++last;
                                pending.set(id, { resolve, reject });
                                send(name, id, message);
                            });
                        },
                    });
                },
            }),
        });
        Object.defineProperty(globalThis, '\(engineName)', {
            value: Object.freeze({
                token,
                allow(recipients) {
                    names = new Set(recipients);
                },
                connect(name) {
                    binding = globalThis[name];
                    delete globalThis[name];
                    waiting.splice(0).forEach((message) => binding(message));
                },
                settle(id, json, refusal) {
                    const request = pending.get(id);
                    pending.delete(id);
                    if (typeof refusal === 'string') {
                        request?.reject(new Error(refusal));
                    } else {
                        request?.resolve(typeof json === 'string' ? JSON.parse(json) : undefined);
                    }
                },
            }),
        });
    }
    """

    /// `script` as the protocol installs it, at the start of every document of every frame.
    static func installed(_ script: PageScript, recipients: [String]) -> String {
        var source = script.source
        if case .app = script.world {
            source = Self.source(recipients: recipients) + source
        }
        if script.injection == .documentEnd {
            source = """
            {
                const run = () => {
                    \(source)
                };
                if (document.readyState === 'loading') {
                    document.addEventListener('DOMContentLoaded', run, { once: true });
                } else {
                    run();
                }
            }
            """
        }
        return script.mainFrameOnly ? "if (window.top === window) {\n\(source)\n}" : source
    }

    /// `body` as a function of `names` whose result comes back as JSON text.
    static func function(_ body: String, names: [String]) -> String {
        """
        async function(\(names.joined(separator: ", "))) {
            return JSON.stringify(await (async () => {
                \(body)
            })(), (key, value) => (typeof value === 'string' ? value.toWellFormed() : value));
        }
        """
    }
}

/// A message of the bridge, as sent by a document.
struct CEFBridgeMessage {
    let recipient: String
    let token: String
    /// 0: no answer expected.
    let id: Int
    let body: Any
    let isMainFrame: Bool
    let origin: FrameOrigin
    let url: URL?

    init?(payload: String) {
        guard let fields = try? JSONSerialization.jsonObject(with: Data(payload.utf8)) as? [String: Any],
              let recipient = fields["name"] as? String, let token = fields["token"] as? String,
              let id = fields["id"] as? Int, let origin = fields["origin"] as? String
        else {
            return nil
        }
        self.recipient = recipient
        self.token = token
        self.id = id
        body = fields["body"] ?? NSNull()
        isMainFrame = fields["main"] as? Bool ?? false
        url = (fields["url"] as? String).flatMap(URL.init(string:))
        // An opaque origin reads "null": no host; a local file keeps its scheme, as with WebKit.
        self.origin = if origin == "null" {
            FrameOrigin(scheme: url?.isFileURL == true ? "file" : "", host: "", port: 0)
        } else {
            FrameOrigin(url: URL(string: origin))
        }
    }
}
