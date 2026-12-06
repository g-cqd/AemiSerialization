/// Derives format-neutral ``CommonCodable`` conformances (`CommonEncodable` + `CommonDecodable`),
/// mirroring `swiftlang/swift-serialization`.
@attached(
    extension,
    conformances: CommonEncodable,
    CommonDecodable,
    names: named(encode(to:)),
    named(init(from:))
)
public macro CommonCodable() = #externalMacro(module: "AemiSerializationMacros", type: "CommonCodableMacro")

/// Derives format-neutral ``CommonEncodable`` (supports `~Copyable` types).
@attached(extension, conformances: CommonEncodable, names: named(encode(to:)))
public macro CommonEncodable() = #externalMacro(module: "AemiSerializationMacros", type: "CommonEncodableMacro")

/// Derives format-neutral ``CommonDecodable``.
@attached(extension, conformances: CommonDecodable, names: named(init(from:)))
public macro CommonDecodable() = #externalMacro(module: "AemiSerializationMacros", type: "CommonDecodableMacro")

/// Derives direct SIMD-backed ``JSONCodable`` conformances (`JSONEncodable` + `JSONDecodable`).
@attached(
    extension,
    conformances: JSONEncodable,
    JSONDecodable,
    names: named(encodeJSON(to:)),
    named(init(fromJSON:))
)
public macro JSONCodable() = #externalMacro(module: "AemiSerializationMacros", type: "JSONCodableMacro")

/// Derives direct ``JSONEncodable`` (supports `~Copyable` types).
@attached(extension, conformances: JSONEncodable, names: named(encodeJSON(to:)))
public macro JSONEncodable() = #externalMacro(module: "AemiSerializationMacros", type: "JSONEncodableMacro")

/// Derives direct ``JSONDecodable``.
@attached(extension, conformances: JSONDecodable, names: named(init(fromJSON:)))
public macro JSONDecodable() = #externalMacro(module: "AemiSerializationMacros", type: "JSONDecodableMacro")

/// Overrides the serialized wire key for a property or enum case.
@attached(peer)
public macro CodingKey(_ name: String) = #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Assigns an integer field key (e.g. Protobuf field number) to a property.
@attached(peer)
public macro CodingKey(_ number: Int) = #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Assigns both string and integer field keys to a property.
@attached(peer)
public macro CodingKey(_ name: String, number: Int) =
    #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Supplies a fallback value when a property's key is absent or `null` during decoding.
@attached(peer)
public macro CodableDefault<T>(_ value: T) = #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Accepts alternate wire keys when decoding a property or enum case.
@attached(peer)
public macro DecodableAlias(_ names: String...) =
    #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Applies a custom bidirectional ``CodingStrategy`` to a property.
@attached(peer)
public macro CodableBy<S: CodingStrategy>(_ strategy: S) =
    #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Applies a custom ``EncodingStrategy`` to a property.
@attached(peer)
public macro EncodableBy<S: EncodingStrategy>(_ strategy: S) =
    #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")

/// Applies a custom ``DecodingStrategy`` to a property.
@attached(peer)
public macro DecodableBy<S: DecodingStrategy>(_ strategy: S) =
    #externalMacro(module: "AemiSerializationMacros", type: "MarkerPeerMacro")
