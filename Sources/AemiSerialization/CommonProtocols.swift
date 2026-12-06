/// A type that can encode itself into any format-neutral ``CommonEncoder`` (supports `~Copyable`).
public protocol CommonEncodable: ~Copyable {
    func encode(to encoder: inout some CommonEncoder & ~Copyable) throws(CodingError.Encoding)
}

/// A type that can decode itself from any format-neutral ``CommonDecoder``.
public protocol CommonDecodable {
    init(from decoder: inout some CommonDecoder) throws(CodingError.Decoding)
}

/// Combined format-neutral codable protocol.
public typealias CommonCodable = CommonEncodable & CommonDecodable

/// Direct high-throughput JSON encoding protocol backed by `AemiJSONCodable._JSONByteWriter`.
public protocol JSONEncodable: ~Copyable {
    func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding)
}

/// Direct high-throughput JSON decoding protocol backed by `AemiJSONCodable._FastDecodeCursor`.
public protocol JSONDecodable {
    init(fromJSON cursor: borrowing AemiJSONDirectCursor) throws(CodingError.Decoding)
}

/// Combined direct JSON codable protocol.
public typealias JSONCodable = JSONEncodable & JSONDecodable

/// Format-neutral streaming encoder protocol (noncopyable so backends can own a `ByteSink` directly).
public protocol CommonEncoder: ~Copyable {
    mutating func encodeNil() throws(CodingError.Encoding)
    mutating func encode(_ value: Bool) throws(CodingError.Encoding)
    mutating func encode(_ value: String) throws(CodingError.Encoding)
    mutating func encode(_ value: Double) throws(CodingError.Encoding)
    mutating func encode(_ value: Float) throws(CodingError.Encoding)
    mutating func encodeSigned(_ value: Int64) throws(CodingError.Encoding)
    mutating func encodeUnsigned(_ value: UInt64) throws(CodingError.Encoding)

    mutating func beginObject(fieldCount: Int) throws(CodingError.Encoding)
    mutating func encodeFieldKey(_ key: CodingFieldKey, isFirst: Bool) throws(CodingError.Encoding)
    mutating func endObject() throws(CodingError.Encoding)

    mutating func beginArray(count: Int) throws(CodingError.Encoding)
    mutating func encodeArraySeparator(isFirst: Bool) throws(CodingError.Encoding)
    mutating func endArray() throws(CodingError.Encoding)

    mutating func beginDictionary(count: Int) throws(CodingError.Encoding)
    mutating func encodeDictionaryKey(_ key: String, isFirst: Bool) throws(CodingError.Encoding)
    mutating func endDictionary() throws(CodingError.Encoding)
}

/// Key view yielded for each field inside `CommonDecoder.forEachField`.
public protocol CommonDecodedKey {
    func matches(_ expected: StaticString) -> Bool
    func matchesInt(_ expected: Int) -> Bool
    func stringDescription() -> String
}

/// Format-neutral streaming decoder protocol.
public protocol CommonDecoder {
    associatedtype FieldKey: CommonDecodedKey

    var elementCountHint: Int { get }
    func decodeNil() -> Bool
    mutating func decode(_ type: Bool.Type) throws(CodingError.Decoding) -> Bool
    mutating func decode(_ type: String.Type) throws(CodingError.Decoding) -> String
    mutating func decode(_ type: Double.Type) throws(CodingError.Decoding) -> Double
    mutating func decode(_ type: Float.Type) throws(CodingError.Decoding) -> Float
    mutating func decodeInteger<T: FixedWidthInteger>(_ type: T.Type) throws(CodingError.Decoding) -> T

    mutating func forEachField(
        _ body: (FieldKey, inout Self) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding)

    mutating func forEachElement(
        _ body: (inout Self) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding)

    mutating func forEachDictionaryEntry(
        _ body: (String, inout Self) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding)
}

extension CommonEncoder where Self: ~Copyable {
    /// Encodes any signed fixed-width integer via `encodeSigned`.
    @inlinable
    public mutating func encode<T: FixedWidthInteger & SignedInteger>(_ value: T) throws(CodingError.Encoding) {
        try encodeSigned(Int64(value))
    }

    /// Encodes any unsigned fixed-width integer via `encodeUnsigned`.
    @inlinable
    public mutating func encode<T: FixedWidthInteger & UnsignedInteger>(_ value: T) throws(CodingError.Encoding) {
        try encodeUnsigned(UInt64(value))
    }

    /// Encodes a nested `CommonEncodable` value.
    @inlinable
    public mutating func encode<T: CommonEncodable & ~Copyable>(_ value: borrowing T) throws(CodingError.Encoding) {
        try value.encode(to: &self)
    }

    /// Encodes a keyed field with automatic separator handling.
    @inlinable
    public mutating func encodeField<T: CommonEncodable & ~Copyable>(
        _ value: borrowing T,
        forKey key: CodingFieldKey,
        isFirst: Bool
    ) throws(CodingError.Encoding) {
        try encodeFieldKey(key, isFirst: isFirst)
        try value.encode(to: &self)
    }
}

extension CommonDecoder {
    @inlinable public var elementCountHint: Int { 0 }

    /// Decodes a nested `CommonDecodable` value.
    @inlinable
    public mutating func decode<T: CommonDecodable>(_ type: T.Type) throws(CodingError.Decoding) -> T {
        try T(from: &self)
    }
}
