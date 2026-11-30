import Foundation
import MatchaCore

/// A drag of a resizing handle (sidebar width, split divider): the value at its start, kept until the drag ends, even
/// a cancelled one, which SwiftUI reports only through a `@GestureState` going back to its initial value (review
/// ON25). Pure type.
public nonisolated struct ResizeDrag<Value: Sendable>: Sendable {
    public private(set) var start: Value?

    public init(
        start: Value? = nil,
    ) {
        self.start = start
    }

    /// The value at the start of the drag: `current` at its first change, the same one until `end`.
    public mutating func begin(at current: Value) -> Value {
        if let start {
            return start
        }
        start = current
        return current
    }

    /// The drag ended or was cancelled: the next one starts from the value of that moment.
    public mutating func end() {
        start = nil
    }
}
