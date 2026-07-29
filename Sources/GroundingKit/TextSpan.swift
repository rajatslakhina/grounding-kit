/// A character range plus the text it covers.
///
/// Offsets are in `Character`s, not UTF-8 bytes, so they line up with what a reader sees when the
/// quoted evidence is shown next to the claim.
public struct TextSpan: Sendable, Equatable, CustomStringConvertible {
    public let offset: Int
    public let length: Int
    public let text: String

    public init(offset: Int, length: Int, text: String) {
        self.offset = offset
        self.length = length
        self.text = text
    }

    public func endOffset() -> Int {
        offset + length
    }

    public var description: String {
        "\(offset)..<\(offset + length) \"\(text)\""
    }
}
