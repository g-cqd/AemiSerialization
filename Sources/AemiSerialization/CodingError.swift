/// Typed serialization errors compatible with Swift 6 typed throws and Embedded Swift.
public enum CodingError {
    /// Typed error thrown during encoding.
    public enum Encoding: Error, Equatable, Sendable {
        case invalidValue(String)
        case nonConformingFloat(Double)
        case limitExceeded(String)
        case unsupported(String)
        case underlying(String)
    }

    /// Typed error thrown during decoding.
    public enum Decoding: Error, Equatable, Sendable {
        case malformedInput(String)
        case missingField(String)
        case typeMismatch(expected: String, context: String)
        case valueOutOfRange(String)
        case unknownCase(String)
        case unsupported(String)
        case underlying(String)
    }
}

/// Identifies a field by its wire string key and/or optional integer field number (e.g. Protobuf).
public struct CodingFieldKey: Sendable {
    public let stringValue: StaticString
    public let intValue: Int?

    @inlinable
    public init(_ stringValue: StaticString, intValue: Int? = nil) {
        self.stringValue = stringValue
        self.intValue = intValue
    }
}
