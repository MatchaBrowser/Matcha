import Foundation

/// The spaces around a piece of text (task 9.1): a translator returns its text without them, but between a link and
/// the rest of its sentence they keep the words apart. Pure type.
public nonisolated struct EdgeWhitespace: Equatable, Sendable {
    public let leading: String
    /// The text without its edge spaces: what is translated.
    public let core: String
    public let trailing: String

    public init(_ text: String) {
        let start = text.firstIndex { !$0.isWhitespace } ?? text.endIndex
        let end = text[start...].lastIndex { !$0.isWhitespace }.map { text.index(after: $0) } ?? start
        leading = String(text[..<start])
        core = String(text[start ..< end])
        trailing = String(text[end...])
    }

    /// `translation` with the edge spaces of the original text in place of its own.
    public func surrounding(_ translation: String) -> String {
        leading + translation.trimmingCharacters(in: .whitespacesAndNewlines) + trailing
    }
}
