import MatchaCore
import MatchaMac
import WebKit

@MainActor
public extension PopupWindowFeatures {
    /// What WebKit passes on from the `window.open` string (verified: each value is given only if the page writes it).
    init(_ features: WKWindowFeatures) {
        self.init(width: features.width?.doubleValue, height: features.height?.doubleValue)
    }
}
