import CSV

/// CSV encoder with unified `RawSpan` closure API.
public struct AemiCSVSerializationEncoder: Sendable {
    public init() {}

    public func encode<T: Encodable, R>(_ rows: [T], into body: (RawSpan) throws -> R) throws -> R {
        try CSVEncoder().encode(rows, into: body)
    }
}

/// CSV decoder with unified `RawSpan` input API.
public struct AemiCSVSerializationDecoder: Sendable {
    public init() {}

    public func decode<T: Decodable>(_ type: [T].Type, from span: RawSpan) throws -> [T] {
        try CSVDecoder().decode(type, from: span)
    }
}
