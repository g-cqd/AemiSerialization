import AemiProtobufCore
public import AemiSerialization

/// Protobuf wire encoder for integer-keyed `@CommonEncodable` types (`@CodingKey(1)`).
public struct AemiProtobufSerializationEncoder: Sendable {
    public var limits: WireLimits

    public init(limits: WireLimits = .default) { self.limits = limits }

    public func encode<T: CommonEncodable & ~Copyable, R>(
        _ value: borrowing T,
        into body: (RawSpan) throws -> R
    ) throws -> R {
        var state = ProtoCommonEncoder(limits: limits)
        try value.encode(to: &state)
        let bytes = state.writer.bytes
        return try bytes.withUnsafeBytes { raw in
            try unsafe body(RawSpan(_unsafeBytes: raw))
        }
    }
}

/// Protobuf wire decoder for integer-keyed `@CommonDecodable` types (`@CodingKey(1)`).
public struct AemiProtobufSerializationDecoder: Sendable {
    public var limits: WireLimits

    public init(limits: WireLimits = .default) { self.limits = limits }

    public func decode<T: CommonDecodable>(_ type: T.Type, from span: RawSpan) throws(CodingError.Decoding) -> T {
        let bytes: [UInt8] = span.withUnsafeBytes { raw in unsafe Array(raw) }
        var dec = ProtoCommonDecoder(bytes: bytes, range: 0 ..< bytes.count, limits: limits)
        return try T(from: &dec)
    }
}

struct ProtoCommonEncoder: CommonEncoder, ~Copyable {
    var writer: WireWriter
    private var currentField: FieldNumber?
    private var inArray = false
    private var depth = 0
    private var messageMarks: [MessageMark] = []

    init(limits: WireLimits) {
        self.writer = WireWriter(limits: limits, reservingCapacity: 128)
    }

    private func requireField() throws(CodingError.Encoding) -> FieldNumber {
        guard let f = currentField else { throw .unsupported("Protobuf requires integer @CodingKey field numbers") }
        return f
    }

    mutating func encodeNil() throws(CodingError.Encoding) {}

    private mutating func emitScalar(
        _ wireType: WireType,
        nonDefault: Bool,
        _ append: (inout WireWriter) -> Void
    ) throws(CodingError.Encoding) {
        let field = try requireField()
        guard inArray || nonDefault else { return }
        writer.appendTag(field, wireType)
        append(&writer)
    }

    mutating func encode(_ value: Bool) throws(CodingError.Encoding) {
        try emitScalar(.varint, nonDefault: value) { $0.appendVarint(value ? 1 : 0) }
    }

    mutating func encode(_ value: String) throws(CodingError.Encoding) {
        try emitScalar(.lengthDelimited, nonDefault: !value.isEmpty) { $0.appendString(value) }
    }

    mutating func encode(_ value: Double) throws(CodingError.Encoding) {
        try emitScalar(.fixed64, nonDefault: value != 0) { $0.appendDouble(value) }
    }

    mutating func encode(_ value: Float) throws(CodingError.Encoding) {
        try emitScalar(.fixed32, nonDefault: value != 0) { $0.appendFloat(value) }
    }

    mutating func encodeSigned(_ value: Int64) throws(CodingError.Encoding) {
        try encodeUnsigned(UInt64(bitPattern: value))
    }

    mutating func encodeUnsigned(_ value: UInt64) throws(CodingError.Encoding) {
        try emitScalar(.varint, nonDefault: value != 0) { $0.appendVarint(value) }
    }

    mutating func beginObject(fieldCount: Int) throws(CodingError.Encoding) {
        if depth > 0 {
            let f = try requireField()
            do throws(WireError) {
                messageMarks.append(try writer.beginMessage(field: f))
            } catch { throw .limitExceeded("\(error)") }
        }
        depth += 1
    }

    mutating func encodeFieldKey(_ key: CodingFieldKey, isFirst: Bool) throws(CodingError.Encoding) {
        guard let num = key.intValue, let fieldNum = FieldNumber(rawValue: UInt32(num)) else {
            throw .unsupported("Missing valid Protobuf field number for '\(key.stringValue)'")
        }
        currentField = fieldNum
    }

    mutating func endObject() throws(CodingError.Encoding) {
        depth -= 1
        if depth > 0, let mark = messageMarks.popLast() {
            do throws(WireError) { try writer.endMessage(mark) } catch { throw .limitExceeded("\(error)") }
        }
    }

    mutating func beginArray(count: Int) throws(CodingError.Encoding) { inArray = true }
    mutating func encodeArraySeparator(isFirst: Bool) throws(CodingError.Encoding) {}
    mutating func endArray() throws(CodingError.Encoding) { inArray = false }
    mutating func beginDictionary(count: Int) throws(CodingError.Encoding) {
        throw .unsupported("Use repeated entries for Protobuf maps")
    }
    mutating func encodeDictionaryKey(_ key: String, isFirst: Bool) throws(CodingError.Encoding) {}
    mutating func endDictionary() throws(CodingError.Encoding) {}
}

struct ProtoDecodedKey: CommonDecodedKey {
    let number: Int
    func matches(_ expected: StaticString) -> Bool { false }
    func matchesInt(_ expected: Int) -> Bool { number == expected }
    func stringDescription() -> String { "#\(number)" }
}

struct ProtoCommonDecoder: CommonDecoder {
    typealias FieldKey = ProtoDecodedKey

    enum Value {
        case message(Range<Int>)
        case varint(UInt64)
        case fixed32(UInt32)
        case fixed64(UInt64)
        case lengthDelimited(Range<Int>)
        case repeated([Value])
    }

    let bytes: [UInt8]
    let value: Value
    let limits: WireLimits
    /// Messages enclosing `value`: the root message is at 0, a field of it at 1, and so on.
    let depth: Int

    init(bytes: [UInt8], range: Range<Int>, limits: WireLimits) {
        self.init(bytes: bytes, value: .message(range), limits: limits, depth: 0)
    }

    init(bytes: [UInt8], value: Value, limits: WireLimits, depth: Int) {
        self.bytes = bytes
        self.value = value
        self.limits = limits
        self.depth = depth
    }

    func decodeNil() -> Bool { false }

    mutating func decode(_ type: Bool.Type) throws(CodingError.Decoding) -> Bool {
        guard case .varint(let v) = value else { throw .typeMismatch(expected: "Bool", context: "wire") }
        return v != 0
    }

    mutating func decode(_ type: String.Type) throws(CodingError.Decoding) -> String {
        guard case .lengthDelimited(let r) = value else { throw .typeMismatch(expected: "String", context: "wire") }
        guard let str = String(validating: bytes[r], as: UTF8.self) else {
            throw .malformedInput("Invalid UTF-8 in protobuf string")
        }
        return str
    }

    mutating func decode(_ type: Double.Type) throws(CodingError.Decoding) -> Double {
        guard case .fixed64(let bits) = value else { throw .typeMismatch(expected: "Double", context: "wire") }
        return Double(bitPattern: bits)
    }

    mutating func decode(_ type: Float.Type) throws(CodingError.Decoding) -> Float {
        guard case .fixed32(let bits) = value else { throw .typeMismatch(expected: "Float", context: "wire") }
        return Float(bitPattern: bits)
    }

    mutating func decodeInteger<T: FixedWidthInteger>(_ type: T.Type) throws(CodingError.Decoding) -> T {
        guard case .varint(let v) = value else { throw .typeMismatch(expected: "\(T.self)", context: "wire") }
        return T.isSigned ? T(truncatingIfNeeded: Int64(bitPattern: v)) : T(truncatingIfNeeded: v)
    }

    mutating func forEachField(
        _ body: (ProtoDecodedKey, inout ProtoCommonDecoder) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        let range: Range<Int>
        switch value {
            case .message(let r), .lengthDelimited(let r): range = r
            default: throw .typeMismatch(expected: "message", context: "wire")
        }
        var grouped: [Int: [Value]] = [:]
        var order: [Int] = []
        do throws(WireError) {
            try WireReader.withReader(over: bytes, in: range, depth: depth, limits: limits) {
                reader throws(WireError) in
                while let tag = try reader.nextTag() {
                    let num = Int(tag.fieldNumber.rawValue)
                    let val: Value
                    switch tag.wireType {
                        case .varint: val = .varint(try reader.readVarint())
                        case .fixed32: val = .fixed32(try reader.readFixed32())
                        case .fixed64: val = .fixed64(try reader.readFixed64())
                        case .lengthDelimited: val = .lengthDelimited(try reader.readPayloadRange())
                        case .startGroup:
                            try reader.skipField(tag)
                            continue
                        case .endGroup:
                            throw WireError.unexpectedEndGroup(at: 0)
                    }
                    if grouped[num] == nil { order.append(num) }
                    grouped[num, default: []].append(val)
                }
            }
        } catch { throw .malformedInput("\(error)") }

        for num in order {
            guard let vals = grouped[num], let last = vals.last else { continue }
            var child = ProtoCommonDecoder(
                bytes: bytes,
                value: vals.count == 1 ? last : .repeated(vals),
                limits: limits,
                depth: depth + 1
            )
            try body(ProtoDecodedKey(number: num), &child)
        }
    }

    mutating func forEachElement(
        _ body: (inout ProtoCommonDecoder) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        let items: [Value]
        if case .repeated(let arr) = value { items = arr } else { items = [value] }
        for item in items {
            var child = ProtoCommonDecoder(bytes: bytes, value: item, limits: limits, depth: depth)
            try body(&child)
        }
    }

    mutating func forEachDictionaryEntry(
        _ body: (String, inout ProtoCommonDecoder) throws(CodingError.Decoding) -> Void
    ) throws(CodingError.Decoding) {
        throw .unsupported("Protobuf dictionary decoding requires map entries")
    }
}
