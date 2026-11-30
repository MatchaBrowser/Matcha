import Foundation

/// Texts of the formatting buttons of the notes editor (`bubble.<item>`).
nonisolated extension NoteEditorTexts {
    static var bubbleItems: [String: String] {
        [
            "bubble.bold": String(
                localized: "Note Bold",
                defaultValue: "Bold (⌘B)",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
            "bubble.italic": String(
                localized: "Note Italic",
                defaultValue: "Italic (⌘I)",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
            "bubble.underline": String(
                localized: "Note Underline",
                defaultValue: "Underline (⌘U)",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
            "bubble.strikethrough": String(
                localized: "Note Strikethrough",
                defaultValue: "Strikethrough",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
            "bubble.code": String(
                localized: "Note Inline Code",
                defaultValue: "Inline Code",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button (code within a line of text)",
            ),
            "bubble.alignLeft": String(
                localized: "Note Align Left",
                defaultValue: "Align Left",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
            "bubble.alignCenter": String(
                localized: "Note Center",
                defaultValue: "Center",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
            "bubble.alignRight": String(
                localized: "Note Align Right",
                defaultValue: "Align Right",
                bundle: .module, comment: "Notes editor: tooltip of a formatting button",
            ),
        ]
    }
}
