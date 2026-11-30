import Foundation
import MatchaCore

/// SF Symbol offered in an icon grid (`SymbolPickerGrid`), with its name read by VoiceOver and shown as a tooltip.
/// The folders' symbols all exist since macOS 11, the Spaces' since macOS 13 at the latest
/// (`name_availability.plist` of CoreGlyphs); a test checks that they exist. The same name is translated once for
/// both lists (same key, same comment).
public nonisolated struct SymbolChoice: Identifiable, Sendable {
    public let name: String
    public let title: LocalizedStringResource

    public init(
        name: String,
        title: LocalizedStringResource,
    ) {
        self.name = name
        self.title = title
    }

    public var id: String {
        name
    }

    /// Icons offered for a pinned folder; “folder”, first, is the default icon.
    public static let folderIcons = [
        SymbolChoice(
            name: "folder",
            title: LocalizedStringResource("Folder", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "folder.fill",
            title: LocalizedStringResource("Filled Folder", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "star",
            title: LocalizedStringResource("Star", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "heart",
            title: LocalizedStringResource("Heart", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "house",
            title: LocalizedStringResource("House", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "briefcase",
            title: LocalizedStringResource("Briefcase", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "book",
            title: LocalizedStringResource("Book", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "graduationcap",
            title: LocalizedStringResource("Graduation Cap", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "cart",
            title: LocalizedStringResource("Shopping Cart", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bag",
            title: LocalizedStringResource("Shopping Bag", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "creditcard",
            title: LocalizedStringResource("Credit Card", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "gamecontroller",
            title: LocalizedStringResource("Game Controller", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "music.note",
            title: LocalizedStringResource("Music", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "film",
            title: LocalizedStringResource("Film", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "photo",
            title: LocalizedStringResource("Photo", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(name: "camera", title: LocalizedStringResource(
            "Camera Icon",
            defaultValue: "Camera",
            bundle: .module,
            comment: "Icon choice (SF Symbol): a photo camera. Distinct from the Camera website permission.",
        )),
        SymbolChoice(
            name: "paintbrush",
            title: LocalizedStringResource("Paintbrush", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "hammer",
            title: LocalizedStringResource("Hammer", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "wrench.and.screwdriver",
            title: LocalizedStringResource("Tools", bundle: .module, comment: "Icon choice (SF Symbol): a wrench and a screwdriver"),
        ),
        SymbolChoice(
            name: "laptopcomputer",
            title: LocalizedStringResource("Laptop", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "terminal",
            title: LocalizedStringResource("Terminal", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "globe",
            title: LocalizedStringResource("Globe", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "airplane",
            title: LocalizedStringResource("Airplane", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "car",
            title: LocalizedStringResource("Car", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "leaf",
            title: LocalizedStringResource("Leaf", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "flame",
            title: LocalizedStringResource("Flame", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bolt",
            title: LocalizedStringResource("Lightning Bolt", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "sparkles",
            title: LocalizedStringResource("Sparkles", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "flag",
            title: LocalizedStringResource("Flag", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bookmark",
            title: LocalizedStringResource("Bookmark", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "tray",
            title: LocalizedStringResource("Tray", bundle: .module, comment: "Icon choice (SF Symbol): an inbox tray"),
        ),
        SymbolChoice(
            name: "doc.text",
            title: LocalizedStringResource("Document", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "chart.bar",
            title: LocalizedStringResource("Chart", bundle: .module, comment: "Icon choice (SF Symbol): a bar chart"),
        ),
        SymbolChoice(
            name: "person.2",
            title: LocalizedStringResource("People", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bubble.left.and.bubble.right",
            title: LocalizedStringResource("Conversation", bundle: .module, comment: "Icon choice (SF Symbol): two speech bubbles"),
        ),
    ]
}
