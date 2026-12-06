/// Bidirectional per-property coding strategy used with `@CodableBy` (mirrors `swift-serialization`).
public protocol EncodingStrategy {
    associatedtype Value
    func encode(_ value: Value, to encoder: inout some CommonEncoder & ~Copyable) throws(CodingError.Encoding)
}

/// Decode-only per-property coding strategy used with `@DecodableBy`.
public protocol DecodingStrategy {
    associatedtype Value
    func decode(from decoder: inout some CommonDecoder) throws(CodingError.Decoding) -> Value
}

/// Combined bidirectional coding strategy used with `@CodableBy`.
public typealias CodingStrategy = EncodingStrategy & DecodingStrategy

/// Encodes and decodes any `LosslessStringConvertible` value as a string.
public struct LosslessStringCodingStrategy<Value: LosslessStringConvertible>: CodingStrategy, Sendable {
    public init() {}

    public func encode(_ value: Value, to encoder: inout some CommonEncoder & ~Copyable) throws(CodingError.Encoding) {
        try encoder.encode(value.description)
    }

    public func decode(from decoder: inout some CommonDecoder) throws(CodingError.Decoding) -> Value {
        let text = try decoder.decode(String.self)
        guard let parsed = Value(text) else {
            throw .valueOutOfRange("Cannot convert '\(text)' to \(Value.self)")
        }
        return parsed
    }
}

/// Applies an element strategy across an array.
public struct ArrayCodingStrategy<Element: CodingStrategy>: CodingStrategy {
    public let element: Element

    public init(_ element: Element) { self.element = element }

    public func encode(
        _ value: [Element.Value],
        to encoder: inout some CommonEncoder & ~Copyable
    ) throws(CodingError.Encoding) {
        try encoder.beginArray(count: value.count)
        for idx in value.indices {
            try encoder.encodeArraySeparator(isFirst: idx == 0)
            try element.encode(value[idx], to: &encoder)
        }
        try encoder.endArray()
    }

    public func decode(from decoder: inout some CommonDecoder) throws(CodingError.Decoding) -> [Element.Value] {
        var result: [Element.Value] = []
        try decoder.forEachElement { elem throws(CodingError.Decoding) in
            result.append(try element.decode(from: &elem))
        }
        return result
    }
}
