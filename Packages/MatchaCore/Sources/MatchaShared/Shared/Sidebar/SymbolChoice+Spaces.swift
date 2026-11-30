import Foundation
import MatchaCore

public nonisolated extension SymbolChoice {
    /// Icons offered for a Space, filled to stay readable at small size in the sidebar. First, the symbols given in
    /// turn to new Spaces (`BrowserSession.spaceSymbols`), in the same order.
    static let spaceIcons = [
        SymbolChoice(
            name: "circle.fill",
            title: LocalizedStringResource("Circle", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "star.fill",
            title: LocalizedStringResource("Star", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "heart.fill",
            title: LocalizedStringResource("Heart", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bolt.fill",
            title: LocalizedStringResource("Lightning Bolt", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "leaf.fill",
            title: LocalizedStringResource("Leaf", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "moon.fill",
            title: LocalizedStringResource("Moon", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "flame.fill",
            title: LocalizedStringResource("Flame", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "briefcase.fill",
            title: LocalizedStringResource("Briefcase", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "house.fill",
            title: LocalizedStringResource("House", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "person.fill",
            title: LocalizedStringResource("Person", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "person.2.fill",
            title: LocalizedStringResource("People", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "building.2.fill",
            title: LocalizedStringResource("Buildings", bundle: .module, comment: "Icon choice (SF Symbol): two office buildings"),
        ),
        SymbolChoice(
            name: "graduationcap.fill",
            title: LocalizedStringResource("Graduation Cap", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "book.fill",
            title: LocalizedStringResource("Book", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "lightbulb.fill",
            title: LocalizedStringResource("Light Bulb", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "paintbrush.fill",
            title: LocalizedStringResource("Paintbrush", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "hammer.fill",
            title: LocalizedStringResource("Hammer", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "wrench.and.screwdriver.fill",
            title: LocalizedStringResource("Tools", bundle: .module, comment: "Icon choice (SF Symbol): a wrench and a screwdriver"),
        ),
        SymbolChoice(
            name: "laptopcomputer",
            title: LocalizedStringResource("Laptop", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "terminal.fill",
            title: LocalizedStringResource("Terminal", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "chart.bar.fill",
            title: LocalizedStringResource("Chart", bundle: .module, comment: "Icon choice (SF Symbol): a bar chart"),
        ),
        SymbolChoice(
            name: "doc.text.fill",
            title: LocalizedStringResource("Document", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bubble.left.and.bubble.right.fill",
            title: LocalizedStringResource("Conversation", bundle: .module, comment: "Icon choice (SF Symbol): two speech bubbles"),
        ),
        SymbolChoice(
            name: "cart.fill",
            title: LocalizedStringResource("Shopping Cart", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "bag.fill",
            title: LocalizedStringResource("Shopping Bag", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "creditcard.fill",
            title: LocalizedStringResource("Credit Card", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "gift.fill",
            title: LocalizedStringResource("Gift", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "gamecontroller.fill",
            title: LocalizedStringResource("Game Controller", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "music.note",
            title: LocalizedStringResource("Music", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "film.fill",
            title: LocalizedStringResource("Film", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(name: "camera.fill", title: LocalizedStringResource(
            "Camera Icon",
            defaultValue: "Camera",
            bundle: .module,
            comment: "Icon choice (SF Symbol): a photo camera. Distinct from the Camera website permission.",
        )),
        SymbolChoice(
            name: "puzzlepiece.fill",
            title: LocalizedStringResource("Puzzle Piece", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "dumbbell.fill",
            title: LocalizedStringResource("Dumbbell", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "fork.knife",
            title: LocalizedStringResource("Fork and Knife", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "cup.and.saucer.fill",
            title: LocalizedStringResource("Coffee Cup", bundle: .module, comment: "Icon choice (SF Symbol): a cup on a saucer"),
        ),
        SymbolChoice(
            name: "pawprint.fill",
            title: LocalizedStringResource("Paw Print", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "airplane",
            title: LocalizedStringResource("Airplane", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "car.fill",
            title: LocalizedStringResource("Car", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "globe",
            title: LocalizedStringResource("Globe", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "mountain.2.fill",
            title: LocalizedStringResource("Mountains", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "tree.fill",
            title: LocalizedStringResource("Tree", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "sun.max.fill",
            title: LocalizedStringResource("Sun", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "cloud.fill",
            title: LocalizedStringResource("Cloud", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "sparkles",
            title: LocalizedStringResource("Sparkles", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
        SymbolChoice(
            name: "flag.fill",
            title: LocalizedStringResource("Flag", bundle: .module, comment: "Icon choice (SF Symbol)"),
        ),
    ]
}
