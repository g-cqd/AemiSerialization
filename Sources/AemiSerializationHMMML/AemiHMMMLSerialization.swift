import AemiHMMML

/// Unified `RawSpan` encoder adapter over any `HMMMLSpanEncoder` (`TOMLEncoder`, `YAMLEncoder`).
public struct AemiHMMMLSerializationEncoder<Backend: HMMMLSpanEncoder & Sendable>: Sendable {
    public let makeBackend: @Sendable () -> Backend

    public init(_ makeBackend: @escaping @Sendable () -> Backend) {
        self.makeBackend = makeBackend
    }

    public func encode<T: Encodable, R>(_ value: T, into body: (RawSpan) throws -> R) throws -> R {
        try makeBackend().encode(value, into: body)
    }
}

/// Unified `RawSpan` decoder adapter over any `HMMMLSpanDecoder` (`TOMLDecoder`, `YAMLDecoder`).
public struct AemiHMMMLSerializationDecoder<Backend: HMMMLSpanDecoder & Sendable>: Sendable {
    public let makeBackend: @Sendable () -> Backend

    public init(_ makeBackend: @escaping @Sendable () -> Backend) {
        self.makeBackend = makeBackend
    }

    public func decode<T: Decodable>(_ type: T.Type, from span: RawSpan) throws -> T {
        try makeBackend().decode(type, from: span)
    }
}

public typealias AemiTOMLSerializationEncoder = AemiHMMMLSerializationEncoder<TOMLEncoder>
public typealias AemiTOMLSerializationDecoder = AemiHMMMLSerializationDecoder<TOMLDecoder>
public typealias AemiYAMLSerializationEncoder = AemiHMMMLSerializationEncoder<YAMLEncoder>
public typealias AemiYAMLSerializationDecoder = AemiHMMMLSerializationDecoder<YAMLDecoder>

extension AemiHMMMLSerializationEncoder where Backend == TOMLEncoder {
    public init() { self.init { TOMLEncoder() } }
}

extension AemiHMMMLSerializationDecoder where Backend == TOMLDecoder {
    public init() { self.init { TOMLDecoder() } }
}

extension AemiHMMMLSerializationEncoder where Backend == YAMLEncoder {
    public init() { self.init { YAMLEncoder() } }
}

extension AemiHMMMLSerializationDecoder where Backend == YAMLDecoder {
    public init() { self.init { YAMLDecoder() } }
}
