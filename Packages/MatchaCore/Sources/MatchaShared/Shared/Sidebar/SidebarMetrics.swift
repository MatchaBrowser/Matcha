import Foundation
import MatchaCore

/// Dimensions of the sidebar.
public nonisolated enum SidebarMetrics {
    public static let defaultWidth = 240.0
    public static let widthRange = 180.0 ... 400.0

    /// Width brought back within the allowed limits.
    public static func clampedWidth(_ width: Double) -> Double {
        min(max(width, widthRange.lowerBound), widthRange.upperBound)
    }
}
