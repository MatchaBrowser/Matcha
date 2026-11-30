/// An isolated world of the app's own, where its scripts run out of the page's reach. Rule WB2, required of every
/// engine: a script that receives messages from the app or sends it some lives in a world of its own; the page can
/// neither see it, call it, nor post to its recipients. The page's world has no `ScriptWorld`: no recipient can be
/// hooked there (`PageScriptInstalling`), nor a function of the app run there (`PageScriptRunning`).
public nonisolated struct ScriptWorld: Hashable, Sendable {
    /// Each engine keeps one world per name: the same name is the same world, for every page.
    public let name: String

    public init(
        name: String,
    ) {
        self.name = name
    }
}

/// A script of the app, injected by the engine into each document of a page.
public nonisolated struct PageScript: Hashable, Sendable {
    /// When the script runs in a document.
    public enum Injection: Hashable, Sendable {
        /// Before any script of the page.
        case documentStart
        /// Once the document is parsed, before its subresources have loaded.
        case documentEnd
    }

    /// Where the script runs.
    public enum World: Hashable, Sendable {
        /// A world of the app's own: the only kind that may talk to the app (WB2).
        case app(ScriptWorld)
        /// The page's own world, for a thin layer the page must see (`Notification`); it never reaches the app.
        case page
    }

    public let source: String
    public let injection: Injection
    /// Only in the main frame, or in every frame (iframes of other sites included).
    public let mainFrameOnly: Bool
    public let world: World

    public init(
        source: String,
        injection: Injection,
        mainFrameOnly: Bool,
        world: World,
    ) {
        self.source = source
        self.injection = injection
        self.mainFrameOnly = mainFrameOnly
        self.world = world
    }
}
