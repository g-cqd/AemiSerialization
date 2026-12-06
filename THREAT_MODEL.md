# Threat Model

This document states the inputs `AemiSerialization` accepts, how far each input is trusted, the limits enforced on untrusted inputs, and the executable tests that verify each limit. It is checked automatically by `swift-ci`.

## Trust boundaries

- **Decoders (`AemiSerializationJSON`, `AemiSerializationProtobuf`, `AemiSerializationHMMML`, `AemiSerializationCSV`)**: every byte buffer handed to a decoder is untrusted. Malformed input surfaces as a typed error (`CodingError.Decoding` for JSON and Protobuf, the backend's own error for TOML, YAML, and CSV) and never as a crash.
- **Encoders**: the values being encoded come from the calling program and are trusted; values that have no wire representation (non-finite floating-point numbers) are rejected with `CodingError.Encoding`.
- **Macros (`AemiSerializationMacros`)**: expand source code the package author wrote; trusted, and run only at compile time.

## Inputs

| Input | Source | Trust | Limit | Tests |
|---|---|---|---|---|
| JSON bytes (`RawSpan` / `[UInt8]`) | Network, files, other processes | untrusted | Strict RFC 8259 parse (`JSONParseOptions.strict`); nesting ≤ 512 containers; missing required fields, type mismatches, and unknown enum cases rejected | `typed CodingError.Decoding reports missing fields and malformed JSON`, `JSON decoding rejects nesting beyond the parser limit on both paths` |
| Protobuf wire bytes (`RawSpan`) | Network, files, other processes | untrusted | `WireLimits`: ≤ 100 nested messages, ≤ 2^31 − 1 bytes per message; truncated varints and invalid UTF-8 strings rejected | `nested Protobuf CommonCodable messages round-trip and reject truncated wire`, `Protobuf decoding rejects nesting beyond the wire limit instead of recursing` |
| TOML, YAML, and CSV bytes (`RawSpan`) | Network, files, other processes | untrusted | Parsed by `AemiHMMML` and `AemiCSV`, which reject malformed documents with their own typed errors | `TOML, YAML, and CSV backends round-trip via RawSpan` |
| Values to encode | Calling program | trusted | Non-finite `Double` and `Float` values rejected | `extreme integers, floats, and NaN rejection work cleanly` |
