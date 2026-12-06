import AemiJSONCodable

/// Shared default conformance for all fixed-width integers on `JSONCodable`.
public protocol _IntegerJSONCodable: FixedWidthInteger, JSONCodable {}
extension _IntegerJSONCodable {
    @inlinable @inline(__always)
    public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        writer.integer(self)
    }
    @inlinable @inline(__always)
    public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        if let v = cursor.inner.currentIntegerOrNil(Self.self) {
            self = v
            return
        }
        throw .typeMismatch(expected: "\(Self.self)", context: "json")
    }
}

extension Int: _IntegerJSONCodable {}
extension Int8: _IntegerJSONCodable {}
extension Int16: _IntegerJSONCodable {}
extension Int32: _IntegerJSONCodable {}
extension Int64: _IntegerJSONCodable {}
extension UInt: _IntegerJSONCodable {}
extension UInt8: _IntegerJSONCodable {}
extension UInt16: _IntegerJSONCodable {}
extension UInt32: _IntegerJSONCodable {}
extension UInt64: _IntegerJSONCodable {}

extension Bool: JSONCodable {
    @inlinable @inline(__always) public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError
        .Encoding)
    {
        writer.bool(self)
    }
    @inlinable @inline(__always) public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        if let v = cursor.inner.currentBoolOrNil() {
            self = v
            return
        }
        throw .typeMismatch(expected: "Bool", context: "json")
    }
}

extension String: JSONCodable {
    @inlinable @inline(__always) public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError
        .Encoding)
    {
        writer.string(self)
    }
    @inlinable @inline(__always) public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        if let v = cursor.inner.currentStringOrNil() {
            self = v
            return
        }
        throw .typeMismatch(expected: "String", context: "json")
    }
}

extension Double: JSONCodable {
    @inlinable @inline(__always) public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError
        .Encoding)
    {
        try writer.double(self)
    }
    @inlinable @inline(__always) public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        if let v = cursor.inner.currentDoubleOrNil() {
            self = v
            return
        }
        throw .typeMismatch(expected: "Double", context: "json")
    }
}

extension Float: JSONCodable {
    @inlinable @inline(__always) public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError
        .Encoding)
    {
        try writer.float(self)
    }
    @inlinable @inline(__always) public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        if let v = cursor.inner.currentFloatOrNil() {
            self = v
            return
        }
        throw .typeMismatch(expected: "Float", context: "json")
    }
}

extension Array: JSONEncodable where Element: JSONEncodable {
    @inlinable
    public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        writer.beginArray()
        for idx in indices {
            if idx > 0 { writer.comma() }
            try self[idx].encodeJSON(to: &writer)
        }
        writer.endArray()
    }
}

extension Array: JSONDecodable where Element: JSONDecodable {
    @inlinable
    public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        guard cursor.inner.isArray else { throw .typeMismatch(expected: "array", context: "json") }
        var result: [Element] = []
        let hint = cursor.memberCount
        if hint > 0 { result.reserveCapacity(hint) }
        try cursor.inner.forEachElement { vi throws(CodingError.Decoding) in
            result.append(try Element(fromJSON: AemiJSONDirectCursor(cursor.inner.cursorAt(vi))))
        }
        self = result
    }
}

extension Dictionary: JSONEncodable where Key == String, Value: JSONEncodable {
    @inlinable
    public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        writer.beginObject()
        var first = true
        for (k, v) in self {
            if !first { writer.comma() }
            writer.dynamicKey(k)
            try v.encodeJSON(to: &writer)
            first = false
        }
        writer.endObject()
    }
}

extension Dictionary: JSONDecodable where Key == String, Value: JSONDecodable {
    @inlinable
    public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        guard cursor.inner.isObject else { throw .typeMismatch(expected: "object", context: "json") }
        var result: [String: Value] = [:]
        let hint = cursor.memberCount
        if hint > 0 { result.reserveCapacity(hint) }
        try cursor.inner.forEachMember { k, vi throws(CodingError.Decoding) in
            result[k.decodedString()] = try Value(fromJSON: AemiJSONDirectCursor(cursor.inner.cursorAt(vi)))
        }
        self = result
    }
}
