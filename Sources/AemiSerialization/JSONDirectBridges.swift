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
    @inlinable public func matches(_ expected: StaticString) -> Bool { raw.matches(expected) }
    @inlinable public func matchesInt(_ expected: Int) -> Bool { false }
    @inlinable public func stringDescription() -> String { raw.decodedString() }
}

/// `CommonDecoder` backed directly by `AemiJSONCodable._FastDecodeCursor` (SIMD Stage-1 tape).
public struct DirectCommonDecoderBridge: CommonDecoder {
    public typealias FieldKey = DirectJSONKey
    public let cursor: _FastDecodeCursor

    @inlinable public init(cursor: _FastDecodeCursor) { self.cursor = cursor }
    @inlinable public var elementCountHint: Int { cursor.memberCount }
    @inlinable public func decodeNil() -> Bool { cursor.currentIsNull }

    @inlinable public mutating func decode(_ type: Bool.Type) throws(CodingError.Decoding) -> Bool {
        try mapDecode("Bool") { try cursor.currentBool() }
    }
    @inlinable public mutating func decode(_ type: String.Type) throws(CodingError.Decoding) -> String {
        try mapDecode("String") { try cursor.currentString() }
    }
    @inlinable public mutating func decode(_ type: Double.Type) throws(CodingError.Decoding) -> Double {
        try mapDecode("Double") { try cursor.currentDouble() }
    }
    @inlinable public mutating func decode(_ type: Float.Type) throws(CodingError.Decoding) -> Float {
        try mapDecode("Float") { try cursor.currentFloat() }
    }
    @inlinable public mutating func decodeInteger<T: FixedWidthInteger>(_ type: T.Type)
        throws(CodingError.Decoding) -> T
    {
        try mapDecode("\(T.self)") { try cursor.currentInteger(T.self) }
    }

    @inlinable @inline(__always) func mapDecode<R>(_ expected: String, _ work: () throws -> R) throws(CodingError
        .Decoding) -> R
    {
        do { return try work() } catch { throw .typeMismatch(expected: expected, context: "\(error)") }
    }

    @inlinable
    public mutating func forEachField(
        _ body: (DirectJSONKey, inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        try walkMembers { key, child throws(CodingError.Decoding) in
            try body(DirectJSONKey(key), &child)
        }
    }

    @inlinable
    public mutating func forEachDictionaryEntry(
        _ body: (String, inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        try walkMembers { key, child throws(CodingError.Decoding) in
            try body(key.decodedString(), &child)
        }
    }

    @inlinable
    public mutating func forEachElement(
        _ body: (inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        var capturedError: CodingError.Decoding?
        do {
            try cursor.forEachElement { vi in
                guard capturedError == nil else { return }
                var child = DirectCommonDecoderBridge(cursor: cursor.cursorAt(vi))
                do throws(CodingError.Decoding) { try body(&child) } catch { capturedError = error }
            }
        } catch { throw .typeMismatch(expected: "array", context: "\(error)") }
        if let err = capturedError { throw err }
    }

    @inlinable @inline(__always)
    func walkMembers(
        _ body: (_FastDecodeCursor._FastKey, inout DirectCommonDecoderBridge) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        do { try cursor.requireObject() } catch { throw .typeMismatch(expected: "object", context: "\(error)") }
        var capturedError: CodingError.Decoding?
        cursor.forEachMember { k, vi in
            guard capturedError == nil else { return }
            var child = DirectCommonDecoderBridge(cursor: cursor.cursorAt(vi))
            do throws(CodingError.Decoding) { try body(k, &child) } catch { capturedError = error }
        }
        if let err = capturedError { throw err }
    }
}
