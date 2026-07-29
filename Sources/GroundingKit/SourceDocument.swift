/// One retrieved passage, exactly as it was handed to the model.
///
/// The text is stored verbatim. Every span this package reports is an offset into *this* string,
/// so a caller can quote the supporting evidence back without having to re-find it.
public struct SourceDocument: Sendable, Equatable {
    public let id: SourceID
    public let title: String
    public let text: String

    public init(id: SourceID, title: String = "", text: String) {
        self.id = id
        self.title = title
        self.text = text
    }
}
