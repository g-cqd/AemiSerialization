public import AemiJSON
public import AemiJSONCodable
import AemiKernel
public import AemiSerialization

/// High-throughput JSON encoder supporting both direct `@JSONEncodable` and format-neutral `@CommonEncodable`
/// with zero-copy `RawSpan` output backed by `AemiKernel.ByteSink`.
public struct AemiJSONSerializationEncoder: Sendable {
    public var initialCapacity: Int

    public init(initialCapacity: Int = 1024) { self.initialCapacity = initialCapacity }

    /// Encodes a `@JSONEncodable` value directly to `ByteSink` and borrows the UTF-8 JSON bytes as a `RawSpan`.
    @inlinable
    public func encodeJSON<T: JSONEncodable & ~Copyable, R>(
        _ value: borrowing T,
        into body: (RawSpan) throws -> R
    ) throws -> R {
        var writer = AemiJSONDirectWriter(capacity: initialCapacity)
        try value.encodeJSON(to: &writer)
        return try writer.withRawSpan(body)
    }

    /// Encodes a `@JSONEncodable` value into an owned `[UInt8]` buffer.
    @inlinable
    public func encodeJSONToBytes<T: JSONEncodable & ~Copyable>(_ value: borrowing T) throws -> [UInt8] {
        var writer = AemiJSONDirectWriter(capacity: initialCapacity)
        try value.encodeJSON(to: &writer)
        return writer.inner.copyBytes()
    }

    /// Encodes a `@CommonEncodable` value (including `~Copyable`) and borrows the UTF-8 JSON bytes as a `RawSpan`.
    @inlinable
    public func encode<T: CommonEncodable & ~Copyable, R>(
        _ value: borrowing T,
        into body: (RawSpan) throws -> R
    ) throws -> R {
        var bridge = DirectCommonEncoderBridge(writer: AemiJSONDirectWriter(capacity: initialCapacity))
        try value.encode(to: &bridge)
        return try bridge.intoWriter().withRawSpan(body)
    }

    /// Encodes a `@CommonEncodable` value into an owned `[UInt8]` buffer.
    @inlinable
    public func encodeToBytes<T: CommonEncodable & ~Copyable>(_ value: borrowing T) throws -> [UInt8] {
        var bridge = DirectCommonEncoderBridge(writer: AemiJSONDirectWriter(capacity: initialCapacity))
        try value.encode(to: &bridge)
        return bridge.intoWriter().inner.copyBytes()
    }
}

/// High-throughput JSON decoder backed by `AemiJSON`'s SIMD Stage-1 tape parser with zero-copy `RawSpan` input.
public struct AemiJSONSerializationDecoder: Sendable {
    public var options: JSONParseOptions

    public init(options: JSONParseOptions = .strict) { self.options = options }

    /// Decodes a `@JSONDecodable` type directly from a borrowed `RawSpan`.
    @inlinable
    public func decodeJSON<T: JSONDecodable>(_ type: T.Type, from span: RawSpan) throws(CodingError.Decoding) -> T {
        try parseSpan(span) { cursor throws(CodingError.Decoding) in
            try T(fromJSON: AemiJSONDirectCursor(cursor))
        }
    }

    /// Decodes a `@JSONDecodable` type from `[UInt8]`.
    @inlinable
    public func decodeJSON<T: JSONDecodable>(_ type: T.Type, from bytes: [UInt8]) throws(CodingError.Decoding) -> T {
        try parseBytes(bytes) { cursor throws(CodingError.Decoding) in
            try T(fromJSON: AemiJSONDirectCursor(cursor))
        }
    }

    /// Decodes a `@CommonDecodable` type directly from a borrowed `RawSpan`.
    @inlinable
    public func decode<T: CommonDecodable>(_ type: T.Type, from span: RawSpan) throws(CodingError.Decoding) -> T {
        try parseSpan(span) { cursor throws(CodingError.Decoding) in
            var bridge = DirectCommonDecoderBridge(cursor: cursor)
            return try T(from: &bridge)
        }
    }

    /// Decodes a `@CommonDecodable` type from `[UInt8]`.
    @inlinable
    public func decode<T: CommonDecodable>(_ type: T.Type, from bytes: [UInt8]) throws(CodingError.Decoding) -> T {
        try parseBytes(bytes) { cursor throws(CodingError.Decoding) in
            var bridge = DirectCommonDecoderBridge(cursor: cursor)
            return try T(from: &bridge)
        }
    }

    @inlinable
    func parseBytes<T>(
        _ bytes: [UInt8],
        _ body: (_FastDecodeCursor) throws(CodingError.Decoding) -> T
    ) throws(CodingError.Decoding) -> T {
        let outcome: Result<T, CodingError.Decoding> = bytes.withUnsafeBytes { raw in
            Result { () throws(CodingError.Decoding) -> T in
                try unsafe parseSpan(RawSpan(_unsafeBytes: raw), body)
            }
        }
        return try outcome.get()
    }

    @inlinable
    func parseSpan<T>(
        _ span: RawSpan,
        _ body: (_FastDecodeCursor) throws(CodingError.Decoding) -> T
    ) throws(CodingError.Decoding) -> T {
        let outcome: Result<T, CodingError.Decoding> = span.withUnsafeBytes { raw in
            do {
                let doc = try unsafe AemiJSON.parse(raw, options: options)
                return try _FastDecodeCursor.withRootCursor(of: doc) { cursor in
                    Result { () throws(CodingError.Decoding) -> T in try body(cursor) }
                }
            } catch let error as CodingError.Decoding {
                return .failure(error)
            } catch {
                return .failure(.malformedInput("\(error)"))
            }
        }
        return try outcome.get()
    }
}
