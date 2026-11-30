import Foundation
import MatchaCore

/// Color of a folder's swatches (text and background): Apple's system colors, in exact 8-bit sRGB (they are
/// identical after a round trip through the database, `ThemeColor.hexString`).
public nonisolated struct FolderColorPreset: Identifiable, Sendable {
    /// Stable identifier (UI tests), never displayed.
    public let id: String
    public let color: ThemeColor
    public let title: LocalizedStringResource

    public static let all = [
        FolderColorPreset(
            "red",
            0xFF3B30,
            LocalizedStringResource("Red", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "orange",
            0xFF9500,
            LocalizedStringResource("Orange", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "yellow",
            0xFFCC00,
            LocalizedStringResource("Yellow", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "green",
            0x34C759,
            LocalizedStringResource("Green", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "turquoise",
            0x30B0C7,
            LocalizedStringResource("Turquoise", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "blue",
            0x007AFF,
            LocalizedStringResource("Blue", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "indigo",
            0x5856D6,
            LocalizedStringResource("Indigo", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "purple",
            0xAF52DE,
            LocalizedStringResource("Purple", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "pink",
            0xFF2D55,
            LocalizedStringResource("Pink", bundle: .module, comment: "Folder color swatch"),
        ),
        FolderColorPreset(
            "gray",
            0x8E8E93,
            LocalizedStringResource("Gray", bundle: .module, comment: "Folder color swatch"),
        ),
    ]

    private init(_ id: String, _ rgb: UInt32, _ title: LocalizedStringResource) {
        self.id = id
        color = ThemeColor(rgb: rgb)
        self.title = title
    }
}
