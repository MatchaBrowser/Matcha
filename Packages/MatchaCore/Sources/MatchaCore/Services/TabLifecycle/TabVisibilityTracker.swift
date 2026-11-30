import Foundation

/// Since when each tab has been hidden (task 5.6). “Visible”: displayed in an open window, selected tab or pane of its
/// split, in the displayed Space; the rest is hidden, including the selected tab of a Space that is not displayed.
/// Updated at each change of what is displayed, with the time of the change.
public nonisolated struct TabVisibilityTracker: Sendable {
    /// Hidden tabs and the time at which they left the screen (or were first seen hidden).
    public private(set) var hiddenSince: [UUID: Date] = [:]

    public init(
        hiddenSince: [UUID: Date] = [:],
    ) {
        self.hiddenSince = hiddenSince
    }

    /// `visible`: displayed tabs; `present`: all open tabs. A tab that leaves the screen is hidden since `now`; a
    /// hidden tab keeps its date; a closed tab is forgotten.
    public mutating func update(visible: Set<UUID>, present: Set<UUID>, now: Date) {
        var next: [UUID: Date] = [:]
        for id in present where !visible.contains(id) {
            next[id] = hiddenSince[id] ?? now
        }
        hiddenSince = next
    }

    public func hiddenSince(_ id: UUID) -> Date? {
        hiddenSince[id]
    }
}
