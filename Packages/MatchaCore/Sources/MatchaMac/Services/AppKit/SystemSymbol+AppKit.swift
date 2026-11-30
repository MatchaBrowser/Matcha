import AppKit
import MatchaCore

/// SF Symbols as this platform knows them.
public nonisolated enum SystemSymbol {
    /// True if this version of the system has the symbol `name` (`"house.fill"`).
    public static func exists(_ name: String) -> Bool {
        NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
    }
}
