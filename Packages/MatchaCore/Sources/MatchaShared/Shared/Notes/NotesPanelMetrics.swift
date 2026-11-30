import Foundation
import MatchaCore

/// Width of the notes panel (task 12.3), shared by the windows like the sidebar's. Pure type.
public nonisolated enum NotesPanelMetrics {
    public static let defaultWidth = 340.0
    public static let minimumWidth = 260.0
    public static let maximumWidth = 640.0
    /// Settings key of the saved width.
    public static let widthKey = "notesPanelWidth"

    public static func clampedWidth(_ width: Double) -> Double {
        width.isFinite ? min(max(width, minimumWidth), maximumWidth) : defaultWidth
    }
}
