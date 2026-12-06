/// Shared default conformance for signed integers on `CommonCodable`.
public protocol _SignedIntegerCommonCodable: FixedWidthInteger, SignedInteger, CommonCodable {}
extension _SignedIntegerCommonCodable {
    @inlinable public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.encodeSigned(Int64(self))
    }
    @inlinable public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = try decoder.decodeInteger(Self.self)
    }
}

/// Shared default conformance for unsigned integers on `CommonCodable`.
public protocol _UnsignedIntegerCommonCodable: FixedWidthInteger, UnsignedInteger, CommonCodable {}
extension _UnsignedIntegerCommonCodable {
    @inlinable public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.encodeUnsigned(UInt64(self))
    }
    @inlinable public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = try decoder.decodeInteger(Self.self)
    }
}

extension Int: _SignedIntegerCommonCodable {}
extension Int8: _SignedIntegerCommonCodable {}
extension Int16: _SignedIntegerCommonCodable {}
extension Int32: _SignedIntegerCommonCodable {}
extension Int64: _SignedIntegerCommonCodable {}
extension UInt: _UnsignedIntegerCommonCodable {}
extension UInt8: _UnsignedIntegerCommonCodable {}
extension UInt16: _UnsignedIntegerCommonCodable {}
extension UInt32: _UnsignedIntegerCommonCodable {}
extension UInt64: _UnsignedIntegerCommonCodable {}

extension Bool: CommonCodable {
    @inlinable public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.encode(self)
    }
    @inlinable public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = try decoder.decode(Bool.self)
    }
}

extension String: CommonCodable {
    @inlinable public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.encode(self)
    }
    @inlinable public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = try decoder.decode(String.self)
    }
}

extension Double: CommonCodable {
    @inlinable public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.encode(self)
    }
    @inlinable public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = try decoder.decode(Double.self)
    }
}

extension Float: CommonCodable {
    @inlinable public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.encode(self)
    }
    @inlinable public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = try decoder.decode(Float.self)
    }
}

extension Array: CommonEncodable where Element: CommonEncodable {
    @inlinable
    public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.beginArray(count: count)
        for idx in indices {
            try encoder.encodeArraySeparator(isFirst: idx == 0)
            try self[idx].encode(to: &encoder)
        }
        try encoder.endArray()
    }
}

extension Array: CommonDecodable where Element: CommonDecodable {
    @inlinable
    public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        var result: [Element] = []
        let hint = decoder.elementCountHint
        if hint > 0 { result.reserveCapacity(hint) }
        try decoder.forEachElement { elem throws(CodingError.Decoding) in
            result.append(try Element(from: &elem))
        }
        self = result
    }
}

extension Dictionary: CommonEncodable where Key == String, Value: CommonEncodable {
    @inlinable
    public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        try encoder.beginDictionary(count: count)
        var first = true
        for (key, value) in self {
            try encoder.encodeDictionaryKey(key, isFirst: first)
            try value.encode(to: &encoder)
            first = false
        }
        try encoder.endDictionary()
    }
}

extension Dictionary: CommonDecodable where Key == String, Value: CommonDecodable {
    @inlinable
    public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        var result: [String: Value] = [:]
        let hint = decoder.elementCountHint
        if hint > 0 { result.reserveCapacity(hint) }
        try decoder.forEachDictionaryEntry { key, elem throws(CodingError.Decoding) in
            result[key] = try Value(from: &elem)
        }
        self = result
    }
}

extension Optional: CommonEncodable where Wrapped: CommonEncodable {
    @inlinable
    public func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
        if let wrapped = self { try wrapped.encode(to: &encoder) } else { try encoder.encodeNil() }
    }
}

extension Optional: CommonDecodable where Wrapped: CommonDecodable {
    @inlinable
    public init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
        self = decoder.decodeNil() ? nil : try Wrapped(from: &decoder)
    }
}
