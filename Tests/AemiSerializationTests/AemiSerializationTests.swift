import AemiSerialization
import AemiSerializationCSV
import AemiSerializationHMMML
import AemiSerializationJSON
import AemiSerializationProtobuf
import Testing

private struct UppercaseStrategy: CodingStrategy {
    typealias Value = String

    func encode(_ value: String, to encoder: inout some CommonEncoder & ~Copyable) throws(CodingError.Encoding) {
        try encoder.encode(value.uppercased())
    }

    func decode(from decoder: inout some CommonDecoder) throws(CodingError.Decoding) -> String {
        try decoder.decode(String.self).uppercased()
    }
}

@CommonCodable
@JSONCodable
private struct ServiceProfile: Equatable {
    let id: Int64
    @CodingKey("service_name")
    @DecodableAlias("serviceName", "name")
    let serviceName: String
    @CodableDefault(8080)
    let port: Int
    var enabled: Bool = true
    @CodableBy(LosslessStringCodingStrategy<Int64>())
    let generation: Int64
    @CodableBy(UppercaseStrategy())
    let region: String?
    let tags: [String]
    let metadata: [String: String]
}

@CommonCodable
@JSONCodable
private enum DeploymentState: Equatable {
    case idle
    @CodingKey("rolling_out")
    @DecodableAlias("deploying")
    case rollingOut(percent: Int, message: String?)
    case failed(Int)
}

@CommonCodable
@JSONCodable
private struct ClusterEnvelope: Equatable {
    @CommonCodable
    @JSONCodable
    struct NodeInfo: Equatable {
        let hostname: String
        let cores: Int
    }

    @CommonCodable
    @JSONCodable
    struct Rack: Equatable {
        let primary: NodeInfo
        let replicas: [NodeInfo]
    }

    let rack: Rack
    let state: DeploymentState
}

@CommonEncodable
private struct NonCopyableMetric: ~Copyable {
    let name: String
    let value: Double
}

@CommonCodable
private struct ProtoPacket: Equatable {
    @CodingKey(1) let id: Int64
    @CodingKey(2) let title: String
    @CodingKey(3) let active: Bool
    @CodingKey(4) let scores: [Int64]
}

@Suite("AemiSerialization multi-format & swift-serialization parity")
struct AemiSerializationTests {
    @Test
    func `CommonCodable and JSONCodable round-trip with CodingKey, DecodableAlias, CodableDefault, and CodableBy`()
        throws
    {
        let original = ServiceProfile(
            id: 42,
            serviceName: "docs-edge",
            port: 3034,
            enabled: true,
            generation: 9_007_199_254_740_993,
            region: "EU-WEST",
            tags: ["swift", "simd"],
            metadata: ["tier": "prod", "proto": "h3"]
        )
        let encoder = AemiJSONSerializationEncoder()
        let decoder = AemiJSONSerializationDecoder()

        // 1. Direct @JSONCodable zero-copy RawSpan round-trip
        let roundTrippedJSON = try encoder.encodeJSON(original) { (span: RawSpan) throws -> ServiceProfile in
            #expect(span.byteCount > 0)
            return try decoder.decodeJSON(ServiceProfile.self, from: span)
        }
        #expect(roundTrippedJSON == original)

        // 2. Format-neutral @CommonCodable zero-copy RawSpan round-trip
        let roundTrippedCommon = try encoder.encode(original) { (span: RawSpan) throws -> ServiceProfile in
            try decoder.decode(ServiceProfile.self, from: span)
        }
        #expect(roundTrippedCommon == original)

        // 3. Verify aliases, out-of-order fields, unknown field skipping, and default values
        let aliased =
            #"{"extra":[1,{"ignored":true}],"generation":"12","name":"legacy","id":7,"tags":[],"metadata":{}}"#
        let fromAlias = try decoder.decode(ServiceProfile.self, from: Array(aliased.utf8))
        #expect(
            fromAlias
                == ServiceProfile(
                    id: 7,
                    serviceName: "legacy",
                    port: 8080,
                    enabled: true,
                    generation: 12,
                    region: nil,
                    tags: [],
                    metadata: [:]
                )
        )
    }

    @Test func `enums and nested sibling structs round-trip via both JSON and Common paths`() throws {
        let cluster = ClusterEnvelope(
            rack: .init(
                primary: .init(hostname: "n1", cores: 12),
                replicas: [.init(hostname: "n2", cores: 8), .init(hostname: "n3", cores: 8)]
            ),
            state: .rollingOut(percent: 65, message: "draining")
        )
        let encoder = AemiJSONSerializationEncoder()
        let decoder = AemiJSONSerializationDecoder()

        let viaJSON = try encoder.encodeJSON(cluster) { span in
            try decoder.decodeJSON(ClusterEnvelope.self, from: span)
        }
        #expect(viaJSON == cluster)

        let viaCommon = try encoder.encode(cluster) { span in
            try decoder.decode(ClusterEnvelope.self, from: span)
        }
        #expect(viaCommon == cluster)
        #expect(viaCommon.rack.primary.hostname == "n1" && viaCommon.rack.primary.cores == 12)
        #expect(viaCommon.rack.replicas.count == 2)

        // Enum alias + unit case + unlabeled case
        let fromAlias = try decoder.decode(
            DeploymentState.self,
            from: Array(#"{"deploying":{"percent":10}}"#.utf8)
        )
        #expect(fromAlias == .rollingOut(percent: 10, message: nil))
        #expect(try decoder.decode(DeploymentState.self, from: Array(#"{"idle":{}}"#.utf8)) == .idle)
        #expect(try decoder.decode(DeploymentState.self, from: Array(#"{"failed":{"_0":503}}"#.utf8)) == .failed(503))
    }

    @Test func `noncopyable CommonEncodable encodes without copying`() throws {
        let metric = NonCopyableMetric(name: "latency_ms", value: 1.25)
        let json = try AemiJSONSerializationEncoder()
            .encode(metric) { span in
                span.withUnsafeBytes { raw in unsafe String(decoding: raw, as: UTF8.self) }
            }
        #expect(json == #"{"name":"latency_ms","value":1.25}"#)
    }

    @Test func `typed CodingError.Decoding reports missing fields and malformed JSON`() {
        let decoder = AemiJSONSerializationDecoder()
        #expect(throws: CodingError.Decoding.self) {
            _ = try decoder.decode(ServiceProfile.self, from: Array(#"{"id":1}"#.utf8))
        }
        #expect(throws: CodingError.Decoding.self) {
            _ = try decoder.decode(ServiceProfile.self, from: Array("{corrupt".utf8))
        }
    }

    @Test func `Protobuf backend encodes and decodes integer-keyed CommonCodable structs`() throws {
        let packet = ProtoPacket(id: 1001, title: "telemetry", active: true, scores: [10, 20, -5])
        let encoder = AemiProtobufSerializationEncoder()
        let decoder = AemiProtobufSerializationDecoder()
        let decoded = try encoder.encode(packet) { (span: RawSpan) throws -> ProtoPacket in
            #expect(span.byteCount > 0)
            return try decoder.decode(ProtoPacket.self, from: span)
        }
        #expect(decoded == packet)
    }

    @Test func `TOML, YAML, and CSV backends round-trip via RawSpan`() throws {
        struct TableRow: Codable, Equatable {
            let name: String
            let count: Int
            let ok: Bool
        }
        let item = TableRow(name: "edge", count: 4, ok: true)

        let fromTOML = try AemiTOMLSerializationEncoder()
            .encode(item) { span in
                try AemiTOMLSerializationDecoder().decode(TableRow.self, from: span)
            }
        #expect(fromTOML == item)

        let fromYAML = try AemiYAMLSerializationEncoder()
            .encode(item) { span in
                try AemiYAMLSerializationDecoder().decode(TableRow.self, from: span)
            }
        #expect(fromYAML == item)

        let rows = [item, TableRow(name: "core", count: 9, ok: false)]
        let fromCSV = try AemiCSVSerializationEncoder()
            .encode(rows) { span in
                try AemiCSVSerializationDecoder().decode([TableRow].self, from: span)
            }
        #expect(fromCSV == rows)
    }
}
