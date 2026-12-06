import AemiMacroSupport

enum CommonCodegen {
    static func encodeStruct(_ fields: [FieldSpec], access: String) -> String {
        var stmts = ["try encoder.beginObject(fieldCount: \(fields.count))"]
        let items = CodegenHelpers.orderedFieldStmts(
            count: fields.count,
            firstIsOptional: fields.first?.isOptional ?? false,
            flagVar: "__first",
            initFlag: "var __first = true"
        ) { idx, track in
            let f = fields[idx]
            let keyExpr = fieldKeyExpr(f)
            let isFirst = track ? "__first" : (idx == 0 ? "true" : "false")
            let clear = track ? "; __first = false" : ""
            if f.isOptional {
                return
                    "if let __v = self.\(f.name) { try encoder.encodeFieldKey(\(keyExpr), isFirst: \(isFirst)); \(writeExpr("__v", strategy: f.encodeStrategy))\(clear) }"
            }
            return
                "try encoder.encodeFieldKey(\(keyExpr), isFirst: \(isFirst))\n        \(writeExpr("self.\(f.name)", strategy: f.encodeStrategy))\(clear)"
        }
        stmts.append(contentsOf: items)
        stmts.append("try encoder.endObject()")
        return """
            @_specialize(exported: true, where E == DirectCommonEncoderBridge)
            \(access)func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
                    \(stmts.joined(separator: "\n        "))
                }
            """
    }

    static func decodeStruct(_ fields: [FieldSpec], access: String) -> String {
        if fields.isEmpty {
            return """
                @_specialize(exported: true, where D == DirectCommonDecoderBridge)
                \(access)init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
                        try decoder.forEachField { _, _ throws(CodingError.Decoding) in }
                        self.init()
                    }
                """
        }
        var lines = fields.enumerated().map { idx, f in "var __f_\(idx): \(f.wrappedType)? = nil" }
        let arms = fields.enumerated()
            .map { idx, f in
                let cond = CodegenHelpers.matchCondition(
                    varName: "__k",
                    primary: f.key,
                    aliases: f.aliases,
                    intKey: f.intKey
                )
                let head = idx == 0 ? "if \(cond) {" : "} else if \(cond) {"
                return "\(head)\n                if !__val.decodeNil() { __f_\(idx) = \(decodeValueExpr(f)) }"
            }
        lines.append("try decoder.forEachField { __k, __val throws(CodingError.Decoding) in")
        lines.append("    " + (arms + ["}"]).joined(separator: "\n            "))
        lines.append("}")

        var args: [String] = []
        for (idx, f) in fields.enumerated() {
            if f.isOptional || f.defaultExpr != nil {
                let rhs = f.defaultExpr.map { "__f_\(idx) ?? (\($0))" } ?? "__f_\(idx)"
                lines.append("let __r_\(idx): \(f.fullType) = \(rhs)")
            } else {
                lines.append(
                    "guard let __r_\(idx) = __f_\(idx) else { throw .missingField(\(SwiftSource.stringLiteral(f.key))) }"
                )
            }
            args.append("\(f.label): __r_\(idx)")
        }
        lines.append("self.init(\(args.joined(separator: ", ")))")
        return """
            @_specialize(exported: true, where D == DirectCommonDecoderBridge)
            \(access)init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
                    \(lines.joined(separator: "\n        "))
                }
            """
    }

    static func encodeEnum(_ cases: [EnumCaseSpec], access: String) -> String {
        let arms = CodegenHelpers.enumEncodeArms(
            cases: cases,
            unitArm: { c in
                "try encoder.encodeFieldKey(CodingFieldKey(\(SwiftSource.stringLiteral(c.key))), isFirst: true); try encoder.beginObject(fieldCount: 0); try encoder.endObject()"
            },
            payloadArm: { c, _ in
                var stmts = [
                    "try encoder.encodeFieldKey(CodingFieldKey(\(SwiftSource.stringLiteral(c.key))), isFirst: true)",
                    "try encoder.beginObject(fieldCount: \(c.params.count))"
                ]
                stmts.append(
                    contentsOf: CodegenHelpers.orderedFieldStmts(
                        count: c.params.count,
                        firstIsOptional: c.params[0].isOptional,
                        flagVar: "__first",
                        initFlag: "var __first = true"
                    ) { pIdx, track in
                        let p = c.params[pIdx]
                        let pKey = "CodingFieldKey(\(SwiftSource.stringLiteral(p.key)))"
                        let isFirst = track ? "__first" : (pIdx == 0 ? "true" : "false")
                        let clear = track ? "; __first = false" : ""
                        if p.isOptional {
                            return
                                "if let __v = __p_\(pIdx) { try encoder.encodeFieldKey(\(pKey), isFirst: \(isFirst)); try __v.encode(to: &encoder)\(clear) }"
                        }
                        return
                            "try encoder.encodeFieldKey(\(pKey), isFirst: \(isFirst)); try __p_\(pIdx).encode(to: &encoder)\(clear)"
                    }
                )
                stmts.append("try encoder.endObject()")
                return stmts.joined(separator: "\n            ")
            }
        )
        return """
            @_specialize(exported: true, where E == DirectCommonEncoderBridge)
            \(access)func encode<E: CommonEncoder & ~Copyable>(to encoder: inout E) throws(CodingError.Encoding) {
                    try encoder.beginObject(fieldCount: 1)
                    switch self {
                    \(arms)
                    }
                    try encoder.endObject()
                }
            """
    }

    static func decodeEnum(_ cases: [EnumCaseSpec], access: String) -> String {
        let branches = CodegenHelpers.enumSwitchBranches(
            cases: cases,
            keyVar: "__ck",
            bodyForCase: { c in
                if c.params.isEmpty {
                    return
                        "try __payload.forEachField { _, _ throws(CodingError.Decoding) in }\n            __result = .\(c.name)"
                }
                var body = c.params.indices.map { "var __p_\($0): \(c.params[$0].wrappedType)? = nil" }
                let pArms = c.params.enumerated()
                    .map { pIdx, p in
                        "\(pIdx == 0 ? "if" : "} else if") __pk.matches(\(SwiftSource.stringLiteral(p.key))) { if !__pv.decodeNil() { __p_\(pIdx) = try \(p.wrappedType)(from: &__pv) }"
                    }
                body.append(
                    "try __payload.forEachField { __pk, __pv throws(CodingError.Decoding) in \((pArms + ["}"]).joined(separator: " ")) }"
                )
                var ctorArgs: [String] = []
                for (pIdx, p) in c.params.enumerated() {
                    body.append(
                        p.isOptional
                            ? "let __v_\(pIdx): \(p.fullType) = __p_\(pIdx)"
                            : "guard let __v_\(pIdx) = __p_\(pIdx) else { throw .missingField(\(SwiftSource.stringLiteral(p.key))) }"
                    )
                    ctorArgs.append(p.label.map { "\($0): __v_\(pIdx)" } ?? "__v_\(pIdx)")
                }
                body.append("__result = .\(c.name)(\(ctorArgs.joined(separator: ", ")))")
                return body.joined(separator: "\n            ")
            },
            unknownBranch: "throw .unknownCase(__ck.stringDescription())"
        )
        return """
            @_specialize(exported: true, where D == DirectCommonDecoderBridge)
            \(access)init<D: CommonDecoder>(from decoder: inout D) throws(CodingError.Decoding) {
                    var __result: Self? = nil
                    try decoder.forEachField { __ck, __payload throws(CodingError.Decoding) in
                        guard __result == nil else { throw .malformedInput("Expected single-key enum object") }
                        \(branches)
                    }
                    guard let __final = __result else { throw .malformedInput("Empty enum object") }
                    self = __final
                }
            """
    }

    private static func fieldKeyExpr(_ f: FieldSpec) -> String {
        let lit = SwiftSource.stringLiteral(f.key)
        return f.intKey.map { "CodingFieldKey(\(lit), intValue: \($0))" } ?? "CodingFieldKey(\(lit))"
    }

    private static func writeExpr(_ expr: String, strategy: String?) -> String {
        strategy.map { "try (\($0)).encode(\(expr), to: &encoder)" } ?? "try (\(expr)).encode(to: &encoder)"
    }

    private static func decodeValueExpr(_ f: FieldSpec) -> String {
        f.decodeStrategy.map { "try (\($0)).decode(from: &__val)" } ?? "try \(f.wrappedType)(from: &__val)"
    }
}
