import Foundation

/// Texts of the notes editor in the app's language (task 12.2), keyed as its page reads them: `slash.<item>.title` and
/// `slash.<item>.description` for the items of the “/” menu, `slash.group.<OpenBlock's group>` for its sections,
/// `bubble.<item>` for the formatting buttons, `placeholder` for an empty note. OpenBlock lets the app replace only
/// these: its other texts (block types of the formatting bar, colors, links, tables) stay in English.
public nonisolated enum NoteEditorTexts {
    public static var current: [String: String] {
        var texts = slashItems.merging(bubbleItems) { first, _ in first }
        texts["placeholder"] = String(
            localized: "Note Placeholder",
            defaultValue: "Type “/” for commands",
            bundle: .module, comment: "Notes editor: text shown in an empty note",
        )
        return texts
    }

    private static var slashItems: [String: String] {
        [
            "slash.group.Basic blocks": String(
                localized: "Note Group Basic",
                defaultValue: "Basic Blocks",
                bundle: .module, comment: "Notes editor, “/” menu: section",
            ),
            "slash.group.Lists": String(
                localized: "Note Group Lists",
                defaultValue: "Lists",
                bundle: .module,
                comment: "Notes editor, “/” menu: section",
            ),
            "slash.group.Layout": String(
                localized: "Note Group Layout",
                defaultValue: "Layout",
                bundle: .module, comment: "Notes editor, “/” menu: section",
            ),
            "slash.heading1.title": String(
                localized: "Note Heading 1",
                defaultValue: "Heading 1",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.heading1.description": String(
                localized: "Note Heading 1 Description",
                defaultValue: "Large section heading",
                bundle: .module, comment: "Notes editor, “/” menu: description of Heading 1",
            ),
            "slash.heading2.title": String(
                localized: "Note Heading 2",
                defaultValue: "Heading 2",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.heading2.description": String(
                localized: "Note Heading 2 Description",
                defaultValue: "Medium section heading",
                bundle: .module, comment: "Notes editor, “/” menu: description of Heading 2",
            ),
            "slash.heading3.title": String(
                localized: "Note Heading 3",
                defaultValue: "Heading 3",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.heading3.description": String(
                localized: "Note Heading 3 Description",
                defaultValue: "Small section heading",
                bundle: .module, comment: "Notes editor, “/” menu: description of Heading 3",
            ),
            "slash.bulletList.title": String(
                localized: "Note Bulleted List",
                defaultValue: "Bulleted List",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.bulletList.description": String(
                localized: "Note Bulleted List Description",
                defaultValue: "Create a bulleted list",
                bundle: .module, comment: "Notes editor, “/” menu: description of Bulleted List",
            ),
            "slash.orderedList.title": String(
                localized: "Note Numbered List",
                defaultValue: "Numbered List",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.orderedList.description": String(
                localized: "Note Numbered List Description",
                defaultValue: "Create a numbered list",
                bundle: .module, comment: "Notes editor, “/” menu: description of Numbered List",
            ),
            "slash.checklist.title": String(
                localized: "Note To-Do List",
                defaultValue: "To-Do List",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.checklist.description": String(
                localized: "Note To-Do List Description",
                defaultValue: "Track tasks with checkboxes",
                bundle: .module, comment: "Notes editor, “/” menu: description of To-Do List",
            ),
            "slash.quote.title": String(
                localized: "Note Quote",
                defaultValue: "Quote",
                bundle: .module,
                comment: "Notes editor, “/” menu: block",
            ),
            "slash.quote.description": String(
                localized: "Note Quote Description",
                defaultValue: "Capture a quotation",
                bundle: .module, comment: "Notes editor, “/” menu: description of Quote",
            ),
            "slash.calloutInfo.title": String(
                localized: "Note Callout",
                defaultValue: "Callout",
                bundle: .module,
                comment: "Notes editor, “/” menu: block",
            ),
            "slash.calloutInfo.description": String(
                localized: "Note Callout Description",
                defaultValue: "Highlight important information",
                bundle: .module, comment: "Notes editor, “/” menu: description of Callout",
            ),
            "slash.calloutWarning.title": String(
                localized: "Note Warning",
                defaultValue: "Warning",
                bundle: .module, comment: "Notes editor, “/” menu: block (a callout)",
            ),
            "slash.calloutWarning.description": String(
                localized: "Note Warning Description",
                defaultValue: "Show a warning message",
                bundle: .module, comment: "Notes editor, “/” menu: description of Warning",
            ),
            "slash.calloutSuccess.title": String(
                localized: "Note Success",
                defaultValue: "Success",
                bundle: .module, comment: "Notes editor, “/” menu: block (a callout)",
            ),
            "slash.calloutSuccess.description": String(
                localized: "Note Success Description",
                defaultValue: "Show a success message",
                bundle: .module, comment: "Notes editor, “/” menu: description of Success",
            ),
            "slash.calloutError.title": String(
                localized: "Note Error",
                defaultValue: "Error",
                bundle: .module, comment: "Notes editor, “/” menu: block (a callout)",
            ),
            "slash.calloutError.description": String(
                localized: "Note Error Description",
                defaultValue: "Show an error message",
                bundle: .module, comment: "Notes editor, “/” menu: description of Error",
            ),
            "slash.codeBlock.title": String(
                localized: "Note Code Block",
                defaultValue: "Code Block",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.codeBlock.description": String(
                localized: "Note Code Block Description",
                defaultValue: "Show a block of code",
                bundle: .module, comment: "Notes editor, “/” menu: description of Code Block",
            ),
            "slash.divider.title": String(
                localized: "Note Divider",
                defaultValue: "Divider",
                bundle: .module,
                comment: "Notes editor, “/” menu: block",
            ),
            "slash.divider.description": String(
                localized: "Note Divider Description",
                defaultValue: "Separate two sections",
                bundle: .module, comment: "Notes editor, “/” menu: description of Divider",
            ),
            "slash.columns2.title": String(
                localized: "Note Two Columns",
                defaultValue: "2 Columns",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.columns2.description": String(
                localized: "Note Two Columns Description",
                defaultValue: "Split into two columns",
                bundle: .module, comment: "Notes editor, “/” menu: description of 2 Columns",
            ),
            "slash.columns3.title": String(
                localized: "Note Three Columns",
                defaultValue: "3 Columns",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.columns3.description": String(
                localized: "Note Three Columns Description",
                defaultValue: "Split into three columns",
                bundle: .module, comment: "Notes editor, “/” menu: description of 3 Columns",
            ),
            "slash.columnsSidebar.title": String(
                localized: "Note Side Column",
                defaultValue: "Side Column",
                bundle: .module, comment: "Notes editor, “/” menu: block (a narrow column on the left and a wide one)",
            ),
            "slash.columnsSidebar.description": String(
                localized: "Note Side Column Description",
                defaultValue: "A narrow column next to the main one",
                bundle: .module, comment: "Notes editor, “/” menu: description of Side Column",
            ),
            "slash.table.title": String(
                localized: "Note Table",
                defaultValue: "Table",
                bundle: .module,
                comment: "Notes editor, “/” menu: block",
            ),
            "slash.table.description": String(
                localized: "Note Table Description",
                defaultValue: "Insert a 3 × 3 table",
                bundle: .module, comment: "Notes editor, “/” menu: description of Table",
            ),
            "slash.table2x2.title": String(
                localized: "Note Small Table",
                defaultValue: "Table 2 × 2",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.table2x2.description": String(
                localized: "Note Small Table Description",
                defaultValue: "Insert a small 2 × 2 table",
                bundle: .module, comment: "Notes editor, “/” menu: description of Table 2 × 2",
            ),
            "slash.table4x4.title": String(
                localized: "Note Large Table",
                defaultValue: "Table 4 × 4",
                bundle: .module, comment: "Notes editor, “/” menu: block",
            ),
            "slash.table4x4.description": String(
                localized: "Note Large Table Description",
                defaultValue: "Insert a large 4 × 4 table",
                bundle: .module, comment: "Notes editor, “/” menu: description of Table 4 × 4",
            ),
        ]
    }
}
