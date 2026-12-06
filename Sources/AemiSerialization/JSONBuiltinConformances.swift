import AemiJSONCodable

/// Shared default conformance for all fixed-width integers on `JSONCodable`.
public protocol _IntegerJSONCodable: FixedWidthInteger, JSONCodable {}
extension _IntegerJSONCodable {
    @inlinable public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        writer.integer(self)
    }
    @inlinable public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        do { self = try cursor.inner.currentInteger(Self.self) } catch {
            throw .typeMismatch(expected: "\(Self.self)", context: "\(error)")
        }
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
    @inlinable public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        writer.bool(self)
    }
    @inlinable public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        do { self = try cursor.inner.currentBool() } catch {
            throw .typeMismatch(expected: "Bool", context: "\(error)")
        }
    }
}

extension String: JSONCodable {
    @inlinable public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        writer.string(self)
    }
    @inlinable public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        do { self = try cursor.inner.currentString() } catch {
            throw .typeMismatch(expected: "String", context: "\(error)")
        }
    }
}

extension Double: JSONCodable {
    @inlinable public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        try writer.double(self)
    }
    @inlinable public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        do { self = try cursor.inner.currentDouble() } catch {
            throw .typeMismatch(expected: "Double", context: "\(error)")
        }
    }
}

extension Float: JSONCodable {
    @inlinable public func encodeJSON(to writer: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
        try writer.float(self)
    }
    @inlinable public init(fromJSON cursor: AemiJSONDirectCursor) throws(CodingError.Decoding) {
        do { self = try cursor.inner.currentFloat() } catch {
            throw .typeMismatch(expected: "Float", context: "\(error)")
        }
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
        var result: [Element] = []
        let hint = cursor.memberCount
        if hint > 0 { result.reserveCapacity(hint) }
        var capturedError: CodingError.Decoding?
        do {
            try cursor.inner.forEachElement { vi in
                guard capturedError == nil else { return }
                do throws(CodingError.Decoding) {
                    result.append(try Element(fromJSON: AemiJSONDirectCursor(cursor.inner.cursorAt(vi))))
                } catch { capturedError = error }
            }
        } catch { throw .typeMismatch(expected: "array", context: "\(error)") }
        if let err = capturedError { throw err }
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
        try cursor.requireObject()
        var result: [String: Value] = [:]
        let hint = cursor.memberCount
        if hint > 0 { result.reserveCapacity(hint) }
        var capturedError: CodingError.Decoding?
        cursor.forEachMember { k, vi in
            guard capturedError == nil else { return }
            do throws(CodingError.Decoding) {
                result[k.decodedString()] = try Value(fromJSON: AemiJSONDirectCursor(cursor.inner.cursorAt(vi)))
            } catch { capturedError = error }
        }
        if let err = capturedError { throw err }
        self = result
    }
}
