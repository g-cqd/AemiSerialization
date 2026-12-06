import AemiMacroSupport
import SwiftSyntax
import SwiftSyntaxMacros

enum CodegenTarget {
    case common
    case json
}

struct FieldSpec {
    let name: String
    let label: String
    let key: String
    let intKey: Int?
    let aliases: [String]
    let fullType: String
    let wrappedType: String
    let isOptional: Bool
    let defaultExpr: String?
    let decodeStrategy: String?
    let encodeStrategy: String?
}

struct EnumParamSpec {
    let label: String?
    let key: String
    let fullType: String
    let wrappedType: String
    let isOptional: Bool
}

struct EnumCaseSpec {
    let name: String
    let key: String
    let aliases: [String]
    let params: [EnumParamSpec]
}

enum ModelExtract {
    static func accessPrefix(of decl: some DeclGroupSyntax, in context: some MacroExpansionContext) -> String {
        func rank(_ modifiers: DeclModifierListSyntax) -> Int {
            for mod in modifiers {
                switch mod.name.tokenKind {
                    case .keyword(.private), .keyword(.fileprivate): return 0
                    case .keyword(.internal): return 1
                    case .keyword(.package): return 2
                    case .keyword(.public), .keyword(.open): return 3
                    default: continue
                }
            }
            return 1
        }
        var effective = rank(decl.modifiers)
        for lexical in context.lexicalContext {
            if let grp = lexical.asProtocol((any DeclGroupSyntax).self) {
                effective = min(effective, rank(grp.modifiers))
            }
        }
        switch effective {
            case 0: return "fileprivate "
            case 2: return "package "
            case 3: return "public "
            default: return ""
        }
    }

    static func enclosingPrefix(of typeName: String) -> String? {
        guard let dot = typeName.lastIndex(of: ".") else { return nil }
        return String(typeName[..<dot])
    }

    static func isIntegerType(_ name: String) -> Bool {
        switch name {
            case "Int", "Int8", "Int16", "Int32", "Int64",
                "UInt", "UInt8", "UInt16", "UInt32", "UInt64":
                return true
            default: return false
        }
    }

    private static func isStdlibType(_ name: String) -> Bool {
        if isIntegerType(name) { return true }
        switch name {
            case "Bool", "String", "Double", "Float", "Data", "Date", "URL", "UUID", "Decimal": return true
            default: return false
        }
    }

    static func qualify(_ syntax: TypeSyntax, prefix: String?, ownNested: Set<String>) -> String {
        guard let prefix else { return syntax.trimmedDescription }
        if let opt = syntax.as(OptionalTypeSyntax.self) {
            return qualify(opt.wrappedType, prefix: prefix, ownNested: ownNested) + "?"
        }
        if let arr = syntax.as(ArrayTypeSyntax.self) {
            return "[" + qualify(arr.element, prefix: prefix, ownNested: ownNested) + "]"
        }
        if let dict = syntax.as(DictionaryTypeSyntax.self) {
            let k = qualify(dict.key, prefix: prefix, ownNested: ownNested)
            let v = qualify(dict.value, prefix: prefix, ownNested: ownNested)
            return "[\(k): \(v)]"
        }
        if let id = syntax.as(IdentifierTypeSyntax.self),
            id.genericArgumentClause == nil,
            !isStdlibType(id.name.text),
            !ownNested.contains(id.name.text)
        {
            return "\(prefix).\(id.name.text)"
        }
        return syntax.trimmedDescription
    }

    static func nestedNames(in block: MemberBlockSyntax) -> Set<String> {
        var names: Set<String> = []
        for m in block.members {
            if let s = m.decl.as(StructDeclSyntax.self) { names.insert(s.name.text) }
            if let e = m.decl.as(EnumDeclSyntax.self) { names.insert(e.name.text) }
            if let c = m.decl.as(ClassDeclSyntax.self) { names.insert(c.name.text) }
            if let t = m.decl.as(TypeAliasDeclSyntax.self) { names.insert(t.name.text) }
        }
        return names
    }

    static func attrArgs(_ attrs: AttributeListSyntax, named target: String) -> [(label: String?, expr: String)] {
        var out: [(String?, String)] = []
        for elem in attrs {
            guard let attr = elem.as(AttributeSyntax.self) else { continue }
            let raw = attr.attributeName.trimmedDescription
            let base = raw.split(separator: ".").last.map(String.init) ?? raw
            guard base == target, let list = attr.arguments?.as(LabeledExprListSyntax.self) else { continue }
            for arg in list { out.append((arg.label?.text, arg.expression.trimmedDescription)) }
        }
        return out
    }

    static func unquote(_ expr: String) -> String? {
        guard expr.count >= 2, expr.first == "\"", expr.last == "\"" else { return nil }
        return String(expr.dropFirst().dropLast())
    }

    static func parseKeyInfo(_ attrs: AttributeListSyntax) -> (name: String?, number: Int?, aliases: [String]) {
        var name: String?
        var number: Int?
        for arg in attrArgs(attrs, named: "CodingKey") {
            if let s = unquote(arg.expr) {
                name = s
            } else if let n = Int(arg.expr) {
                number = n
            }
        }
        let aliases = attrArgs(attrs, named: "DecodableAlias").compactMap { unquote($0.expr) }
        return (name, number, aliases)
    }

    static func argumentLabel(for name: String) -> String {
        guard name.count >= 2, name.first == "`", name.last == "`" else { return name }
        let stripped = String(name.dropFirst().dropLast())
        return stripped == "inout" ? name : stripped
    }

    static func isComputed(_ block: AccessorBlockSyntax?) -> Bool {
        guard let block else { return false }
        switch block.accessors {
            case .getter: return true
            case .accessors(let list):
                return list.contains {
                    let kind = $0.accessorSpecifier.tokenKind
                    return kind == .keyword(.get) || kind == .keyword(.set)
                }
        }
    }

    private static func resolveType(
        _ syntax: TypeSyntax,
        prefix: String?,
        own: Set<String>
    ) -> (full: String, wrapped: String, isOptional: Bool) {
        let opt = syntax.as(OptionalTypeSyntax.self)
        let base = qualify(opt?.wrappedType ?? syntax, prefix: prefix, ownNested: own)
        return (opt != nil ? base + "?" : base, base, opt != nil)
    }

    static func fields(from decl: StructDeclSyntax, prefix: String?) -> [FieldSpec]? {
        let own = nestedNames(in: decl.memberBlock)
        var result: [FieldSpec] = []
        for varDecl in decl.memberBlock.members.compactMap({ $0.decl.as(VariableDeclSyntax.self) }) {
            let mods = varDecl.modifiers.map(\.name.text)
            if mods.contains("static") || mods.contains("lazy") { continue }
            let keyInfo = parseKeyInfo(varDecl.attributes)
            let macroDef = attrArgs(varDecl.attributes, named: "CodableDefault").first?.expr
            let both = attrArgs(varDecl.attributes, named: "CodableBy").first?.expr
            let decStrat = attrArgs(varDecl.attributes, named: "DecodableBy").first?.expr ?? both
            let encStrat = attrArgs(varDecl.attributes, named: "EncodableBy").first?.expr ?? both

            for binding in varDecl.bindings where !isComputed(binding.accessorBlock) {
                guard let id = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier else { continue }
                guard let typeSyntax = binding.typeAnnotation?.type else { return nil }
                let resolved = resolveType(typeSyntax, prefix: prefix, own: own)
                result.append(
                    FieldSpec(
                        name: id.text,
                        label: argumentLabel(for: id.text),
                        key: keyInfo.name ?? (id.identifier?.name ?? id.text),
                        intKey: keyInfo.number,
                        aliases: keyInfo.aliases,
                        fullType: resolved.full,
                        wrappedType: resolved.wrapped,
                        isOptional: resolved.isOptional,
                        defaultExpr: macroDef ?? binding.initializer?.value.trimmedDescription,
                        decodeStrategy: decStrat,
                        encodeStrategy: encStrat
                    )
                )
            }
        }
        return result
    }

    static func enumCases(from decl: EnumDeclSyntax, prefix: String?) -> [EnumCaseSpec] {
        let own = nestedNames(in: decl.memberBlock)
        var cases: [EnumCaseSpec] = []
        for caseDecl in decl.memberBlock.members.compactMap({ $0.decl.as(EnumCaseDeclSyntax.self) }) {
            let keyInfo = parseKeyInfo(caseDecl.attributes)
            for elem in caseDecl.elements {
                let params: [EnumParamSpec] = (elem.parameterClause?.parameters ?? []).enumerated()
                    .map { idx, p in
                        let lbl = p.firstName?.text
                        let opt = p.type.as(OptionalTypeSyntax.self)
                        let base = qualify(opt?.wrappedType ?? p.type, prefix: prefix, ownNested: own)
                        return EnumParamSpec(
                            label: lbl,
                            key: lbl ?? "_\(idx)",
                            fullType: opt != nil ? base + "?" : base,
                            wrappedType: base,
                            isOptional: opt != nil
                        )
                    }
                cases.append(
                    EnumCaseSpec(
                        name: elem.name.text,
                        key: keyInfo.name ?? elem.name.text,
                        aliases: keyInfo.aliases,
                        params: params
                    )
                )
            }
        }
        return cases
    }
}
