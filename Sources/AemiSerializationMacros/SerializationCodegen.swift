import AemiMacroSupport
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

enum SerializationCodegen {
    static func expand(
        node: AttributeSyntax,
        declaration: some DeclGroupSyntax,
        type: some TypeSyntaxProtocol,
        target: CodegenTarget,
        emitEncode: Bool,
        emitDecode: Bool,
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        let typeName = type.trimmedDescription
        let prefix = ModelExtract.enclosingPrefix(of: typeName)
        let access = ModelExtract.accessPrefix(of: declaration, in: context)
        let conformances = conformanceList(target: target, emitEncode: emitEncode, emitDecode: emitDecode)

        let pair: (encode: String, decode: String)
        if let structDecl = declaration.as(StructDeclSyntax.self) {
            guard let fields = ModelExtract.fields(from: structDecl, prefix: prefix) else {
                context.diagnose(
                    MacroDiagnostics.make(
                        node,
                        domain: "AemiSerialization",
                        id: "explicit-type",
                        "Explicit property types are required",
                        severity: .note
                    )
                )
                return []
            }
            pair = emitMembers(
                target: target,
                emitEncode: emitEncode,
                emitDecode: emitDecode,
                common: (
                    { CommonCodegen.encodeStruct(fields, access: access) },
                    { CommonCodegen.decodeStruct(fields, access: access) }
                ),
                json: (
                    { JSONCodegen.encodeStruct(fields, access: access) },
                    { JSONCodegen.decodeStruct(fields, access: access) }
                )
            )
        } else if let enumDecl = declaration.as(EnumDeclSyntax.self) {
            let cases = ModelExtract.enumCases(from: enumDecl, prefix: prefix)
            guard !cases.isEmpty else { return [] }
            pair = emitMembers(
                target: target,
                emitEncode: emitEncode,
                emitDecode: emitDecode,
                common: (
                    { CommonCodegen.encodeEnum(cases, access: access) },
                    { CommonCodegen.decodeEnum(cases, access: access) }
                ),
                json: (
                    { JSONCodegen.encodeEnum(cases, access: access) },
                    { JSONCodegen.decodeEnum(cases, access: access) }
                )
            )
        } else {
            return []
        }

        return [
            try ExtensionDeclSyntax(
                """
                extension \(raw: typeName): \(raw: conformances) {
                    \(raw: pair.encode)
                    \(raw: pair.decode)
                }
                """
            )
        ]
    }

    private static func emitMembers(
        target: CodegenTarget,
        emitEncode: Bool,
        emitDecode: Bool,
        common: (encode: () -> String, decode: () -> String),
        json: (encode: () -> String, decode: () -> String)
    ) -> (encode: String, decode: String) {
        let selected = target == .common ? common : json
        return (emitEncode ? selected.encode() : "", emitDecode ? selected.decode() : "")
    }

    private static func conformanceList(target: CodegenTarget, emitEncode: Bool, emitDecode: Bool) -> String {
        switch target {
            case .common:
                return [emitEncode ? "CommonEncodable" : nil, emitDecode ? "CommonDecodable" : nil]
                    .compactMap { $0 }.joined(separator: ", ")
            case .json:
                return [emitEncode ? "JSONEncodable" : nil, emitDecode ? "JSONDecodable" : nil]
                    .compactMap { $0 }.joined(separator: ", ")
        }
    }
}
