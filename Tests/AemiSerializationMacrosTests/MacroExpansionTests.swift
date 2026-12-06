import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

@testable import AemiSerializationMacros

final class MacroExpansionTests: XCTestCase {
    private let macros: [String: any Macro.Type] = [
        "CommonCodable": CommonCodableMacro.self,
        "JSONCodable": JSONCodableMacro.self,
        "CodingKey": MarkerPeerMacro.self,
        "DecodableAlias": MarkerPeerMacro.self,
        "CodableDefault": MarkerPeerMacro.self,
        "CodableBy": MarkerPeerMacro.self
    ]

    func testCommonCodableExpandsStructWithKeyAndDefault() {
        assertMacroExpansion(
            """
            @CommonCodable
            struct User {
                @CodingKey("user_id") let id: Int
                @CodableDefault("anon") let name: String
            }
            """,
            expandedSource: """
                struct User {
                    let id: Int
                    let name: String
                }

                extension User: CommonEncodable, CommonDecodable {
                    @_specialize(exported: true, where E == DirectCommonEncoderBridge)
                    func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
                        try encoder.beginObject(fieldCount: 2)
                        try encoder.encodeFieldKey(CodingFieldKey("user_id"), isFirst: true)
                        try (self.id).encode(to: &encoder)
                        try encoder.encodeFieldKey(CodingFieldKey("name"), isFirst: false)
                        try (self.name).encode(to: &encoder)
                        try encoder.endObject()
                    }
                    @_specialize(exported: true, where D == DirectCommonDecoderBridge)
                    init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
                        var __f_0: Int? = nil
                        var __f_1: String? = nil
                        try decoder.forEachField { __k, __val throws(CodingError.Decoding) in
                            if __k.matches("user_id") {
                                if !__val.decodeNil() {
                                    __f_0 = try Int(from: &__val)
                                }
                            } else if __k.matches("name") {
                                if !__val.decodeNil() {
                                    __f_1 = try String(from: &__val)
                                }
                            }
                        }
                        guard let __r_0 = __f_0 else {
                            throw .missingField("user_id")
                        }
                        let __r_1: String = __f_1 ?? ("anon")
                        self.init(id: __r_0, name: __r_1)
                    }
                }
                """,
            macros: macros
        )
    }
}
