import AemiSerialization
import AemiSerializationJSON
import AemiSerializationProtobuf
import Testing

@CommonCodable
@JSONCodable
private struct EmptyModel: Equatable {}

@CommonCodable
@JSONCodable
private struct ExtremeNumbers: Equatable {
    let min64: Int64
    let max64: Int64
    let maxU64: UInt64
    let score: Double
    let ratio: Float
    let ids: [Int64]
}

@CommonCodable
@JSONCodable
private struct ArrayStrategyHolder: Equatable {
    @CodableBy(ArrayCodingStrategy(LosslessStringCodingStrategy<Int>()))
    let numbers: [Int]
}

@CommonCodable
private struct NestedProtoOuter: Equatable {
    @CommonCodable
    struct Inner: Equatable {
        @CodingKey(1) let code: Int32
        @CodingKey(2) let text: String
    }

    @CodingKey(1) let tag: String
    @CodingKey(2) let inner: Inner
}

@Suite("AemiSerialization edge cases and hostile inputs")
struct EdgeCaseAndResilienceTests {
    @Test func `empty struct round-trips on both JSON and Common paths`() throws {
        let enc = AemiJSONSerializationEncoder()
        let dec = AemiJSONSerializationDecoder()
        let outJSON = try enc.encodeJSONToBytes(EmptyModel())
        #expect(String(decoding: outJSON, as: UTF8.self) == "{}")
        #expect(try dec.decodeJSON(EmptyModel.self, from: outJSON) == EmptyModel())

        let outCommon = try enc.encodeToBytes(EmptyModel())
        #expect(String(decoding: outCommon, as: UTF8.self) == "{}")
        #expect(try dec.decode(EmptyModel.self, from: outCommon) == EmptyModel())
    }

    @Test func `extreme integers, floats, and NaN rejection work cleanly`() throws {
        let model = ExtremeNumbers(
            min64: .min,
            max64: .max,
            maxU64: .max,
            score: -0.000125,
            ratio: 3.5,
            ids: [-1, 0, .max]
        )
        let enc = AemiJSONSerializationEncoder()
        let dec = AemiJSONSerializationDecoder()

        let jsonBytes = try enc.encodeJSONToBytes(model)
        #expect(try dec.decodeJSON(ExtremeNumbers.self, from: jsonBytes) == model)
        #expect(try dec.decode(ExtremeNumbers.self, from: jsonBytes) == model)

        let badFloat = ExtremeNumbers(min64: 0, max64: 0, maxU64: 0, score: .nan, ratio: 0, ids: [])
        #expect(throws: CodingError.Encoding.self) {
            _ = try enc.encodeJSONToBytes(badFloat)
        }
        #expect(throws: CodingError.Encoding.self) {
            _ = try enc.encodeToBytes(badFloat)
        }
    }

    @Test func `ArrayCodingStrategy composes with LosslessStringCodingStrategy`() throws {
        let holder = ArrayStrategyHolder(numbers: [1, -42, 9999])
        let enc = AemiJSONSerializationEncoder()
        let dec = AemiJSONSerializationDecoder()
        let bytes = try enc.encodeJSONToBytes(holder)
        #expect(String(decoding: bytes, as: UTF8.self) == #"{"numbers":["1","-42","9999"]}"#)
        #expect(try dec.decodeJSON(ArrayStrategyHolder.self, from: bytes) == holder)
        #expect(try dec.decode(ArrayStrategyHolder.self, from: bytes) == holder)
    }

    @Test func `nested Protobuf CommonCodable messages round-trip and reject truncated wire`() throws {
        let msg = NestedProtoOuter(tag: "root", inner: .init(code: 200, text: "hello 🌐"))
        let enc = AemiProtobufSerializationEncoder()
        let dec = AemiProtobufSerializationDecoder()
        let decoded = try enc.encode(msg) { span in
            try dec.decode(NestedProtoOuter.self, from: span)
        }
        #expect(decoded == msg)
        #expect(decoded.inner.code == 200)

        // Truncated varint rejects cleanly with typed CodingError.Decoding
        let corrupt: [UInt8] = [0x0A, 0xFF]
        _ = corrupt.withUnsafeBytes { raw in
            #expect(throws: CodingError.Decoding.self) {
                _ = try unsafe dec.decode(NestedProtoOuter.self, from: RawSpan(_unsafeBytes: raw))
            }
        }
    }
}
