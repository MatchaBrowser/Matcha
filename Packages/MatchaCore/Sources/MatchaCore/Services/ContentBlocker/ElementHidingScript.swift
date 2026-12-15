import Foundation

/// Hides the elements the blocklists name, in every frame: in a world of its own (WB2), a script asks the app for the
/// style sheet of its document, then for that of the classes and identifiers it finds in the page as it changes.
@MainActor
public enum ElementHidingScript {
    public static let world = ScriptWorld(name: "MatchaElementHiding")
    static let handlerName = "matchaElementHiding"
    /// Classes and identifiers in a message.
    nonisolated static let maximumCount = 2000

    static func install(in scripts: any PageScriptInstalling, handler: any PageScriptReplyingHandler) {
        scripts.receiveMessagesWithReply(named: handlerName, in: world, with: handler)
        scripts.install(PageScript(source: source, injection: .documentStart, mainFrameOnly: false, world: .app(world)))
    }

    static let source = """
    (() => {
        const app = \(PageScriptBridge.recipient(handlerName));
        if (!app || !/^https?:$/.test(location.protocol)) {
            return;
        }
        const hide = css => {
            if (css) {
                const sheet = new CSSStyleSheet();
                sheet.replaceSync(css);
                document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
            }
        };
        const ask = found => app.request({ found }).then(hide, () => {});
        ask(null);
        const seen = new Set();
        let found = [];
        let timer = 0;
        const send = () => {
            timer = 0;
            while (found.length) {
                ask(found.splice(0, \(maximumCount)));
            }
        };
        const add = token => {
            if (token.length < 100 && !seen.has(token)) {
                seen.add(token);
                found.push(token);
                timer = timer || setTimeout(send, 20);
            }
        };
        const read = element => {
            if (element.id && typeof element.id === 'string') {
                add('#' + element.id);
            }
            element.classList?.forEach(name => add('.' + name));
        };
        new MutationObserver(changes => {
            for (const change of changes) {
                if (change.type === 'attributes') {
                    read(change.target);
                }
                for (const node of change.addedNodes) {
                    if (node.nodeType === 1) {
                        read(node);
                        node.querySelectorAll('[id],[class]').forEach(read);
                    }
                }
            }
        }).observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ['id', 'class'] });
        document.querySelectorAll('[id],[class]').forEach(read);
    })();
    """
}

/// Answers the script of a page with style sheets, while the page is blocked (`ContentBlockerService`).
final class ElementHidingMessageHandler: PageScriptReplyingHandler {
    /// Style sheet for the document at an address, of what was found in it.
    private let styleSheet: @MainActor (String, [String]?) async -> String

    init(styleSheet: @escaping @MainActor (String, [String]?) async -> String) {
        self.styleSheet = styleSheet
    }

    func receive(_ message: PageScriptMessage, reply: PageScriptReply) {
        guard let body = message.body as? [String: Any], let host = message.frame.origin.siteOrigin else {
            reply.refuse("Malformed message")
            return
        }
        let found = (body["found"] as? [String]).map { Array($0.prefix(ElementHidingScript.maximumCount)) }
        let url = message.frame.url?.absoluteString ?? host.key
        Task { await reply(styleSheet(url, found)) }
    }
}
