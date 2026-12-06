# AemiSerialization

High-throughput, macro-driven serialization for Swift 6 (`macOS 15+` / Linux) providing source-compatible macro ergonomics with `swiftlang/swift-serialization` over Aemi's SIMD and zero-copy codecs.

## Modules

- **`AemiSerialization`** — Core protocols (`CommonEncodable`, `CommonDecodable`, `CommonCodable`, `JSONEncodable`, `JSONDecodable`, `JSONCodable`), typed errors (`CodingError`), strategies (`CodingStrategy`, `LosslessStringCodingStrategy`, `ArrayCodingStrategy`), and macros (`@CommonCodable`, `@CommonEncodable`, `@CommonDecodable`, `@JSONCodable`, `@JSONEncodable`, `@JSONDecodable`, `@CodingKey`, `@DecodableAlias`, `@CodableDefault`, `@CodableBy`, `@EncodableBy`, `@DecodableBy`). Supports `~Copyable` types, nested sibling structs, enums with associated values, and zero Foundation dependency.
- **`AemiSerializationJSON`** — Zero-copy `RawSpan` JSON encoder/decoder backed by `AemiJSON`'s SIMD Stage-1 tape and `AemiKernel.ByteSink`.
- **`AemiSerializationProtobuf`** — `RawSpan` Protobuf wire encoder/decoder for integer-keyed `@CommonCodable` structs (`@CodingKey(1)`).
- **`AemiSerializationHMMML`** — `RawSpan` TOML and YAML adapters over `AemiHMMML`.
- **`AemiSerializationCSV`** — `RawSpan` CSV adapter over `AemiCSV`.

## Requirements

- Swift 6.4+
- macOS 15+ (uses `RawSpan` without requiring macOS 26/27 compatibility shims) or Linux
