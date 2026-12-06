public import AemiJSONCodable

/// `CommonEncoder` backed directly by `AemiJSONDirectWriter`.
public struct DirectCommonEncoderBridge: CommonEncoder, ~Copyable {
    public var writer: AemiJSONDirectWriter

    @inlinable public init(writer: consuming AemiJSONDirectWriter) { self.writer = writer }
    @inlinable public consuming func intoWriter() -> AemiJSONDirectWriter { writer }

    @inlinable public mutating func encodeNil() throws(CodingError.Encoding) { writer.writeNull() }
    @inlinable public mutating func encode(_ value: Bool) throws(CodingError.Encoding) { writer.bool(value) }
    @inlinable public mutating func encode(_ value: String) throws(CodingError.Encoding) { writer.string(value) }
    @inlinable public mutating func encode(_ value: Double) throws(CodingError.Encoding) { try writer.double(value) }
    @inlinable public mutating func encode(_ value: Float) throws(CodingError.Encoding) { try writer.float(value) }
    @inlinable public mutating func encodeSigned(_ value: Int64) throws(CodingError.Encoding) { writer.integer(value) }
    @inlinable public mutating func encodeUnsigned(_ value: UInt64) throws(CodingError.Encoding) {
        writer.integer(value)
    }

    @inlinable public mutating func beginObject(fieldCount: Int) throws(CodingError.Encoding) { writer.beginObject() }
    @inlinable public mutating func encodeFieldKey(_ key: CodingFieldKey, isFirst: Bool) throws(CodingError.Encoding) {
        if !isFirst { writer.comma() }
        writer.key(key.stringValue)
    }
    @inlinable public mutating func endObject() throws(CodingError.Encoding) { writer.endObject() }

    @inlinable public mutating func beginArray(count: Int) throws(CodingError.Encoding) { writer.beginArray() }
    @inlinable public mutating func encodeArraySeparator(isFirst: Bool) throws(CodingError.Encoding) {
        if !isFirst { writer.comma() }
    }
    @inlinable public mutating func endArray() throws(CodingError.Encoding) { writer.endArray() }

    @inlinable public mutating func beginDictionary(count: Int) throws(CodingError.Encoding) { writer.beginObject() }
    @inlinable public mutating func encodeDictionaryKey(_ key: String, isFirst: Bool) throws(CodingError.Encoding) {
        if !isFirst { writer.comma() }
        writer.dynamicKey(key)
    }
    @inlinable public mutating func endDictionary() throws(CodingError.Encoding) { writer.endObject() }
}

/// Key wrapper over `_FastDecodeCursor._FastKey` for `DirectCommonDecoderBridge`.
public struct DirectJSONKey: CommonDecodedKey {
    public let raw: _FastDecodeCursor._FastKey

    @inlinable public init(_ raw: _FastDecodeCursor._FastKey) { self.raw = raw }
    @inlinable @inline(__always) public func matches(_ expected: StaticString) -> Bool { raw.matches(expected) }
    @inlinable @inline(__always) public func matchesInt(_ expected: Int) -> Bool { false }
    @inlinable public func stringDescription() -> String { raw.decodedString() }
}

/// `CommonDecoder` backed directly by `AemiJSONCodable._FastDecodeCursor` (SIMD Stage-1 tape, zero-throw hot path).
public struct DirectCommonDecoderBridge: CommonDecoder {
    public typealias FieldKey = DirectJSONKey
    public let cursor: _FastDecodeCursor

    @inlinable public init(cursor: _FastDecodeCursor) { self.cursor = cursor }
    @inlinable @inline(__always) public var elementCountHint: Int { cursor.memberCount }
    @inlinable @inline(__always) public func decodeNil() -> Bool { cursor.currentIsNull }

    @inlinable @inline(__always) public mutating func decode(_ type: Bool.Type) throws(CodingError.Decoding) -> Bool {
        if let v = cursor.currentBoolOrNil() { return v }
        throw .typeMismatch(expected: "Bool", context: "json")
    }
    @inlinable @inline(__always) public mutating func decode(_ type: String.Type) throws(CodingError.Decoding) -> String
    {
        if let v = cursor.currentStringOrNil() { return v }
        throw .typeMismatch(expected: "String", context: "json")
    }
    @inlinable @inline(__always) public mutating func decode(_ type: Double.Type) throws(CodingError.Decoding) -> Double
    {
        if let v = cursor.currentDoubleOrNil() { return v }
        throw .typeMismatch(expected: "Double", context: "json")
    }
    @inlinable @inline(__always) public mutating func decode(_ type: Float.Type) throws(CodingError.Decoding) -> Float {
        if let v = cursor.currentFloatOrNil() { return v }
        throw .typeMismatch(expected: "Float", context: "json")
    }
    @inlinable @inline(__always) public mutating func decodeInteger<T: FixedWidthInteger>(_ type: T.Type)
        throws(CodingError.Decoding) -> T
    {
        if let v = cursor.currentIntegerOrNil(T.self) { return v }
        throw .typeMismatch(expected: "\(T.self)", context: "json")
    }

    @inlinable @inline(__always)
    public mutating func forEachField(
        _ body: (DirectJSONKey, inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        guard cursor.isObject else { throw .typeMismatch(expected: "object", context: "json") }
        try cursor.forEachMember { k, vi throws(CodingError.Decoding) in
            var child = DirectCommonDecoderBridge(cursor: cursor.cursorAt(vi))
            try body(DirectJSONKey(k), &child)
        }
    }

    @inlinable @inline(__always)
    public mutating func forEachDictionaryEntry(
        _ body: (String, inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        guard cursor.isObject else { throw .typeMismatch(expected: "object", context: "json") }
        try cursor.forEachMember { k, vi throws(CodingError.Decoding) in
            var child = DirectCommonDecoderBridge(cursor: cursor.cursorAt(vi))
            try body(k.decodedString(), &child)
        }
    }

    @inlinable @inline(__always)
    public mutating func forEachElement(
        _ body: (inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        guard cursor.isArray else { throw .typeMismatch(expected: "array", context: "json") }
        try cursor.forEachElement { vi throws(CodingError.Decoding) in
            var child = DirectCommonDecoderBridge(cursor: cursor.cursorAt(vi))
            try body(&child)
        }
    }
}
