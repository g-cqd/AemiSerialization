import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxMacros

@main
struct AemiSerializationMacrosPlugin: CompilerPlugin {
    let providingMacros: [any Macro.Type] = [
        CommonCodableMacro.self,
        CommonEncodableMacro.self,
        CommonDecodableMacro.self,
        JSONCodableMacro.self,
        JSONEncodableMacro.self,
        JSONDecodableMacro.self,
        MarkerPeerMacro.self
    ]
}

struct MarkerPeerMacro: PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] { [] }
}

protocol SerializationExtensionMacro: ExtensionMacro {
    static var targetKind: CodegenTarget { get }
    static var emitEncode: Bool { get }
    static var emitDecode: Bool { get }
}

extension SerializationExtensionMacro {
    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        try SerializationCodegen.expand(
            node: node,
            declaration: declaration,
            type: type,
            target: targetKind,
            emitEncode: emitEncode,
            emitDecode: emitDecode,
            in: context
        )
    }
}

struct CommonCodableMacro: SerializationExtensionMacro {
    static let targetKind = CodegenTarget.common
    static let emitEncode = true
    static let emitDecode = true
}

struct CommonEncodableMacro: SerializationExtensionMacro {
    static let targetKind = CodegenTarget.common
    static let emitEncode = true
    static let emitDecode = false
}

struct CommonDecodableMacro: SerializationExtensionMacro {
    static let targetKind = CodegenTarget.common
    static let emitEncode = false
    static let emitDecode = true
}

struct JSONCodableMacro: SerializationExtensionMacro {
    static let targetKind = CodegenTarget.json
    static let emitEncode = true
    static let emitDecode = true
}

struct JSONEncodableMacro: SerializationExtensionMacro {
    static let targetKind = CodegenTarget.json
    static let emitEncode = true
    static let emitDecode = false
}

struct JSONDecodableMacro: SerializationExtensionMacro {
    static let targetKind = CodegenTarget.json
    static let emitEncode = false
    static let emitDecode = true
}
