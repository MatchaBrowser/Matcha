import MatchaCore
import MatchaMac
import WebKit

public extension NavigationKind {
    /// The kind of a WebKit navigation; a kind added by a later WebKit counts as `.other`.
    nonisolated init(_ type: WKNavigationType) {
        switch type {
        case .linkActivated:
            self = .linkActivated
        case .formSubmitted:
            self = .formSubmitted
        case .backForward:
            self = .backForward
        case .reload:
            self = .reload
        case .formResubmitted:
            self = .formResubmitted
        case .other:
            self = .other
        @unknown default:
            self = .other
        }
    }
}
