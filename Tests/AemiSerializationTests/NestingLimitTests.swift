import AemiSerialization
import AemiSerializationJSON
import AemiSerializationProtobuf
import Testing

@CommonCodable
private struct ProtoTreeNode: Equatable {
    @CodingKey(1) var children: [ProtoTreeNode] = []
}

@CommonCodable
@JSONCodable
private struct JSONTreeNode: Equatable {
    var children: [JSONTreeNode] = []
}

/// Wire bytes of `levels` messages each holding the next one in field 1.
private func nestedProtoMessage(levels: Int) -> [UInt8] {
    var payload: [UInt8] = []
    for _ in 0 ..< levels {
        var length = UInt64(payload.count)
        var prefix: [UInt8] = [0x0A]
        while length >= 0x80 {
            prefix.append(UInt8(truncatingIfNeeded: length) | 0x80)
            length >>= 7
        }
        prefix.append(UInt8(length))
        payload = prefix + payload
    }
    return payload
}

private func nestedJSONTree(levels: Int) -> [UInt8] {
    Array(
        (String(repeating: #"{"children":["#, count: levels) + #"{"children":[]}"#
            + String(repeating: "]}", count: levels))
            .utf8
    )
}

private func treeDepth(_ node: ProtoTreeNode) -> Int {
    var depth = 0
    var current = node
    while let next = current.children.first {
        depth += 1
        current = next
    }
    return depth
}

@Suite("AemiSerialization nesting limits")
struct NestingLimitTests {
    @Test func `Protobuf decoding accepts nesting within the wire limit`() throws {
        let bytes = nestedProtoMessage(levels: 50)
        let decoded = try bytes.withUnsafeBytes { raw in
            try unsafe AemiProtobufSerializationDecoder().decode(ProtoTreeNode.self, from: RawSpan(_unsafeBytes: raw))
        }
        #expect(treeDepth(decoded) == 50)
    }

    @Test func `Protobuf decoding rejects nesting beyond the wire limit instead of recursing`() {
        let bytes = nestedProtoMessage(levels: 150)
        _ = bytes.withUnsafeBytes { raw in
            #expect(throws: CodingError.Decoding.self) {
                _ = try unsafe AemiProtobufSerializationDecoder()
                    .decode(ProtoTreeNode.self, from: RawSpan(_unsafeBytes: raw))
            }
        }
    }

    @Test func `JSON decoding rejects nesting beyond the parser limit on both paths`() {
        let bytes = nestedJSONTree(levels: 300)
        let decoder = AemiJSONSerializationDecoder()
        #expect(throws: CodingError.Decoding.self) { _ = try decoder.decode(JSONTreeNode.self, from: bytes) }
        #expect(throws: CodingError.Decoding.self) { _ = try decoder.decodeJSON(JSONTreeNode.self, from: bytes) }
    }

    @Test func `JSON decoding accepts nesting within the parser limit on both paths`() throws {
        let bytes = nestedJSONTree(levels: 50)
        let decoder = AemiJSONSerializationDecoder()
        let viaCommon = try decoder.decode(JSONTreeNode.self, from: bytes)
        let viaJSON = try decoder.decodeJSON(JSONTreeNode.self, from: bytes)
        #expect(viaCommon == viaJSON)
        #expect(viaCommon.children.count == 1)
    }
}
