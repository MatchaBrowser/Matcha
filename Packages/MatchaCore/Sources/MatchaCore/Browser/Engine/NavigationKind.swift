/// What starts a navigation, in the terms of every engine (`NavigationPolicy`, `PageMenuWindowRequest`): each engine's
/// adapter converts its own type (`NavigationKind+WebKit`), so that the rules never depend on the engine.
public nonisolated enum NavigationKind: Hashable, Sendable {
    /// A link the user activated (click, Return).
    case linkActivated
    case formSubmitted
    /// A move in the tab's back/forward history.
    case backForward
    case reload
    /// A form sent again (reload or history of a page reached by a form).
    case formResubmitted
    /// Anything else: a script, `window.open`, a load started by the app, “… in New Window” of the context menu.
    case other
}
