public import AemiJSONCodable

/// High-throughput JSON writer backed directly by `AemiJSONCodable._JSONByteWriter` (`ByteSink` + SIMD escaping + Dragonbox).
public struct AemiJSONDirectWriter: ~Copyable {
    public var inner: _JSONByteWriter

    @inlinable
    public init(capacity: Int = 1024) {
        self.inner = _JSONByteWriter(capacity: capacity, options: JSONEncodingOptions(), maxDepth: 128)
    }

    @inlinable public mutating func beginObject() { inner.beginObject() }
    @inlinable public mutating func endObject() { inner.endObject() }
    @inlinable public mutating func beginArray() { inner.beginArray() }
    @inlinable public mutating func endArray() { inner.endArray() }
    @inlinable public mutating func comma() { inner.comma() }
    @inlinable public mutating func key(_ k: StaticString) { inner.key(k) }
    @inlinable public mutating func dynamicKey(_ k: String) { inner.dynamicKey(k) }
    @inlinable public mutating func writeNull() { inner.null() }
    @inlinable public mutating func bool(_ v: Bool) { inner.bool(v) }
    @inlinable public mutating func string(_ v: String) { inner.string(v) }
    @inlinable public mutating func integer<T: FixedWidthInteger>(_ v: T) { inner.integer(v) }

    @inlinable
    public mutating func double(_ v: Double) throws(CodingError.Encoding) {
        guard v.isFinite else { throw .nonConformingFloat(v) }
        do { try inner.double(v) } catch { throw .underlying("\(error)") }
    }

    @inlinable
    public mutating func float(_ v: Float) throws(CodingError.Encoding) {
        guard v.isFinite else { throw .nonConformingFloat(Double(v)) }
        do { try inner.float(v) } catch { throw .underlying("\(error)") }
    }

    @inlinable
    public mutating func encode<T: JSONEncodable & ~Copyable>(_ value: borrowing T) throws(CodingError.Encoding) {
        try value.encodeJSON(to: &self)
    }

    @inlinable
    public mutating func encodeWithStrategy<S: EncodingStrategy>(
        _ value: S.Value,
        using strategy: S
    ) throws(CodingError.Encoding) {
        var bridge = DirectCommonEncoderBridge(writer: consume self)
        do throws(CodingError.Encoding) {
            try strategy.encode(value, to: &bridge)
            self = bridge.intoWriter()
        } catch {
            self = bridge.intoWriter()
            throw error
        }
    }

    @inlinable @inline(__always)
    public func withRawSpan<R>(_ body: (RawSpan) throws -> R) throws -> R {
        try inner.withRawSpan(body)
    }
}

/// High-throughput JSON tape cursor backed directly by `AemiJSONCodable._FastDecodeCursor`.
public struct AemiJSONDirectCursor {
    public let inner: _FastDecodeCursor

    @inlinable public init(_ inner: _FastDecodeCursor) { self.inner = inner }
    @inlinable public var memberCount: Int { inner.memberCount }
    @inlinable public var firstMemberSlot: Int { inner.firstMemberSlot }

    @inlinable @inline(__always)
    public func requireObject() throws(CodingError.Decoding) {
        do { try inner.requireObject() } catch { throw .typeMismatch(expected: "object", context: "\(error)") }
    }

    @inlinable @inline(__always)
    public func matchExpectedMember(at slot: Int, key: StaticString) -> (Int, Int)? {
        inner.matchExpectedMember(at: slot, key: key)
    }

    @inlinable @inline(__always)
    public func forEachMember(_ body: (_FastDecodeCursor._FastKey, Int) -> Void) {
        inner.forEachMember(body)
    }

    @inlinable public func isNull(at vi: Int) -> Bool { vi < 0 || inner.isNullAt(vi) }

    @inlinable @inline(__always)
    func mapField<R>(_ key: StaticString, _ read: () throws -> R) throws(CodingError.Decoding) -> R {
        do { return try read() } catch { throw .missingField("\(key): \(error)") }
    }

    @inlinable @inline(__always)
    public func stringAt(_ vi: Int, _ key: StaticString) throws(CodingError.Decoding) -> String {
        try mapField(key) { try inner.stringAt(vi, key) }
    }

    @inlinable public func stringIfPresentAt(_ vi: Int) -> String? { inner.stringIfPresentAt(vi) }

    @inlinable @inline(__always)
    public func boolAt(_ vi: Int, _ key: StaticString) throws(CodingError.Decoding) -> Bool {
        try mapField(key) { try inner.boolAt(vi, key) }
    }

    @inlinable public func boolIfPresentAt(_ vi: Int) -> Bool? { inner.boolIfPresentAt(vi) }

    @inlinable @inline(__always)
    public func doubleAt(_ vi: Int, _ key: StaticString) throws(CodingError.Decoding) -> Double {
        try mapField(key) { try inner.doubleAt(vi, key) }
    }

    @inlinable public func doubleIfPresentAt(_ vi: Int) -> Double? { inner.doubleIfPresentAt(vi) }

    @inlinable @inline(__always)
    public func floatAt(_ vi: Int, _ key: StaticString) throws(CodingError.Decoding) -> Float {
        try mapField(key) { try inner.floatAt(vi, key) }
    }

    @inlinable public func floatIfPresentAt(_ vi: Int) -> Float? { inner.floatIfPresentAt(vi) }

    @inlinable @inline(__always)
    public func integerAt<T: FixedWidthInteger>(_ vi: Int, _ key: StaticString, _ type: T.Type)
        throws(CodingError.Decoding) -> T
    {
        try mapField(key) { try inner.integerAt(vi, key, type) }
    }

    @inlinable public func integerIfPresentAt<T: FixedWidthInteger>(_ vi: Int, _ type: T.Type) -> T? {
        inner.integerIfPresentAt(vi, type)
    }

    @inlinable @inline(__always)
    public func decodeAt<T: JSONDecodable>(_ type: T.Type, _ vi: Int, _ key: StaticString)
        throws(CodingError.Decoding) -> T
    {
        guard vi >= 0 else { throw .missingField("\(key)") }
        return try T(fromJSON: AemiJSONDirectCursor(inner.cursorAt(vi)))
    }

    @inlinable @inline(__always)
    public func decodeIfPresentAt<T: JSONDecodable>(_ type: T.Type, _ vi: Int)
        throws(CodingError.Decoding) -> T?
    {
        guard vi >= 0, !inner.isNullAt(vi) else { return nil }
        return try T(fromJSON: AemiJSONDirectCursor(inner.cursorAt(vi)))
    }

    @inlinable @inline(__always)
    public func decodeWithStrategy<S: DecodingStrategy>(
        _ vi: Int,
        _ key: StaticString,
        using strategy: S
    ) throws(CodingError.Decoding) -> S.Value {
        guard vi >= 0 else { throw .missingField("\(key)") }
        var bridge = DirectCommonDecoderBridge(cursor: inner.cursorAt(vi))
        return try strategy.decode(from: &bridge)
    }

    @inlinable @inline(__always)
    public func decodeIfPresentWithStrategy<S: DecodingStrategy>(
        _ vi: Int,
        using strategy: S
    ) throws(CodingError.Decoding) -> S.Value? {
        guard vi >= 0, !inner.isNullAt(vi) else { return nil }
        var bridge = DirectCommonDecoderBridge(cursor: inner.cursorAt(vi))
        return try strategy.decode(from: &bridge)
    }

    @inlinable @inline(__always)
    public func singleEnumCase() throws(CodingError.Decoding) -> (_FastDecodeCursor._FastKey, AemiJSONDirectCursor) {
        do {
            let (k, c) = try inner.singleEnumCase()
            return (k, AemiJSONDirectCursor(c))
        } catch {
            throw .malformedInput("\(error)")
        }
    }

    @inlinable @inline(__always)
    public func unknownEnumCase(_ key: _FastDecodeCursor._FastKey) -> CodingError.Decoding {
        .unknownCase("\(inner.unknownEnumCase(key))")
    }
}
