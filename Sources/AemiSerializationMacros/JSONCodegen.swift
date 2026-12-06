import AemiMacroSupport

enum JSONCodegen {
    private enum ScalarKind: String {
        case string = "String"
        case bool = "Bool"
        case double = "Double"
        case float = "Float"
    }

    static func encodeStruct(_ fields: [FieldSpec], access: String) -> String {
        guard let first = fields.first else {
            return
                "\(access)func encodeJSON(to w: inout AemiJSONDirectWriter) throws(CodingError.Encoding) { w.beginObject(); w.endObject() }"
        }
        let lines = CodegenHelpers.orderedFieldStmts(
            count: fields.count,
            firstIsOptional: first.isOptional,
            flagVar: "__wrote",
            initFlag: "var __wrote = false"
        ) { idx, track in
            let f = fields[idx]
            let comma = idx == 0 ? "" : (track ? "if __wrote { w.comma() }; " : "w.comma(); ")
            let mark = track ? "; __wrote = true" : ""
            let val = f.isOptional ? "__v" : "self.\(f.name)"
            let core = "\(comma)w.key(\(SwiftSource.stringLiteral(f.key))); \(writeValue(val, f))\(mark)"
            return f.isOptional ? "if let __v = self.\(f.name) { \(core) }" : core
        }
        return """
            \(access)func encodeJSON(to w: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
                    w.beginObject()
                    \(lines.joined(separator: "\n        "))
                    w.endObject()
                }
            """
    }

    static func decodeStruct(_ fields: [FieldSpec], access: String) -> String {
        if fields.isEmpty {
            return """
                \(access)init(fromJSON c: borrowing AemiJSONDirectCursor) throws(CodingError.Decoding) {
                        try c.requireObject()
                        self.init()
                    }
                """
        }
        let ctorArgs = fields.enumerated().map { idx, f in "\(f.label): __f_\(idx)" }.joined(separator: ", ")
        var lines = ["try c.requireObject()"]
        lines.append(contentsOf: fields.indices.map { "var __vi_\($0) = -1" })

        if fields.count >= 2 && fields.count <= 32 {
            var fast = ["if c.memberCount == \(fields.count) {", "    var __slot = c.firstMemberSlot"]
            for (idx, f) in fields.enumerated() {
                fast.append(
                    "    if let (__v\(idx), __n\(idx)) = c.matchExpectedMember(at: __slot, key: \(SwiftSource.stringLiteral(f.key))) {"
                )
                fast.append("        __vi_\(idx) = __v\(idx); __slot = __n\(idx)")
            }
            for (idx, f) in fields.enumerated() { fast.append("        let __f_\(idx) = \(decodeFieldExpr(f, idx))") }
            fast.append("        self.init(\(ctorArgs)); return")
            for _ in fields.indices { fast.append("    }") }
            for idx in fields.indices { fast.append("    __vi_\(idx) = -1") }
            fast.append("}")
            lines.append(contentsOf: fast)
        }

        let dispatch = fields.enumerated()
            .map { idx, f in
                let cond = CodegenHelpers.matchCondition(varName: "__k", primary: f.key, aliases: f.aliases)
                return "\(idx == 0 ? "if" : "else if") \(cond) { __vi_\(idx) = __v }"
            }
            .joined(separator: " ")
        lines.append("c.forEachMember { __k, __v in \(dispatch) }")
        lines.append(contentsOf: fields.enumerated().map { idx, f in "let __f_\(idx) = \(decodeFieldExpr(f, idx))" })
        lines.append("self.init(\(ctorArgs))")
        return """
            \(access)init(fromJSON c: borrowing AemiJSONDirectCursor) throws(CodingError.Decoding) {
                    \(lines.joined(separator: "\n        "))
                }
            """
    }

    static func encodeEnum(_ cases: [EnumCaseSpec], access: String) -> String {
        let arms = CodegenHelpers.enumEncodeArms(
            cases: cases,
            unitArm: { c in "w.key(\(SwiftSource.stringLiteral(c.key))); w.beginObject(); w.endObject()" },
            payloadArm: { c, _ in
                var stmts = ["w.key(\(SwiftSource.stringLiteral(c.key)))", "w.beginObject()"]
                stmts.append(
                    contentsOf: CodegenHelpers.orderedFieldStmts(
                        count: c.params.count,
                        firstIsOptional: c.params[0].isOptional,
                        flagVar: "__wrote",
                        initFlag: "var __wrote = false"
                    ) { pIdx, track in
                        let p = c.params[pIdx]
                        let comma = pIdx == 0 ? "" : (track ? "if __wrote { w.comma() }; " : "w.comma(); ")
                        let mark = track ? "; __wrote = true" : ""
                        let val = p.isOptional ? "__v" : "__p_\(pIdx)"
                        let core =
                            "\(comma)w.key(\(SwiftSource.stringLiteral(p.key))); \(writeScalarOrNested(val, wrapped: p.wrappedType))\(mark)"
                        return p.isOptional ? "if let __v = __p_\(pIdx) { \(core) }" : core
                    }
                )
                stmts.append("w.endObject()")
                return stmts.joined(separator: "\n            ")
            }
        )
        return """
            \(access)func encodeJSON(to w: inout AemiJSONDirectWriter) throws(CodingError.Encoding) {
                    w.beginObject()
                    switch self {
                    \(arms)
                    }
                    w.endObject()
                }
            """
    }

    static func decodeEnum(_ cases: [EnumCaseSpec], access: String) -> String {
        let branches = CodegenHelpers.enumSwitchBranches(
            cases: cases,
            keyVar: "__ck",
            bodyForCase: { c in
                if c.params.isEmpty { return "try __payload.requireObject()\n            self = .\(c.name)" }
                var body = ["try __payload.requireObject()"]
                body.append(contentsOf: c.params.indices.map { "var __vi_\($0) = -1" })
                let dispatch = c.params.enumerated()
                    .map { pIdx, p in
                        "\(pIdx == 0 ? "if" : "else if") __k.matches(\(SwiftSource.stringLiteral(p.key))) { __vi_\(pIdx) = __v }"
                    }
                    .joined(separator: " ")
                body.append("__payload.forEachMember { __k, __v in \(dispatch) }")
                var ctorArgs: [String] = []
                for (pIdx, p) in c.params.enumerated() {
                    let expr =
                        p.isOptional
                        ? decodeOptExpr("__payload", p.wrappedType, "__vi_\(pIdx)")
                        : decodeReqExpr(
                            "__payload",
                            p.fullType,
                            p.wrappedType,
                            "__vi_\(pIdx)",
                            SwiftSource.stringLiteral(p.key)
                        )
                    body.append("let __p_\(pIdx) = \(expr)")
                    ctorArgs.append(p.label.map { "\($0): __p_\(pIdx)" } ?? "__p_\(pIdx)")
                }
                body.append("self = .\(c.name)(\(ctorArgs.joined(separator: ", ")))")
                return body.joined(separator: "\n            ")
            },
            unknownBranch: "throw c.unknownEnumCase(__ck)"
        )
        return """
            \(access)init(fromJSON c: borrowing AemiJSONDirectCursor) throws(CodingError.Decoding) {
                    let (__ck, __payload) = try c.singleEnumCase()
                    \(branches)
                }
            """
    }

    private static func writeValue(_ expr: String, _ f: FieldSpec) -> String {
        f.encodeStrategy.map { "try w.encodeWithStrategy(\(expr), using: \($0))" }
            ?? writeScalarOrNested(expr, wrapped: f.wrappedType)
    }

    private static func writeScalarOrNested(_ expr: String, wrapped: String) -> String {
        if ModelExtract.isIntegerType(wrapped) { return "w.integer(\(expr))" }
        switch ScalarKind(rawValue: wrapped) {
            case .string: return "w.string(\(expr))"
            case .bool: return "w.bool(\(expr))"
            case .double: return "try w.double(\(expr))"
            case .float: return "try w.float(\(expr))"
            case nil: return "try w.encode(\(expr))"
        }
    }

    private static func scalarMethod(_ kind: ScalarKind, optional: Bool) -> String {
        switch (kind, optional) {
            case (.string, true): "stringIfPresentAt"
            case (.bool, true): "boolIfPresentAt"
            case (.double, true): "doubleIfPresentAt"
            case (.float, true): "floatIfPresentAt"
            case (.string, false): "stringAt"
            case (.bool, false): "boolAt"
            case (.double, false): "doubleAt"
            case (.float, false): "floatAt"
        }
    }

    private static func decodeFieldExpr(_ f: FieldSpec, _ idx: Int) -> String {
        let vi = "__vi_\(idx)"
        let keyLit = SwiftSource.stringLiteral(f.key)
        if let strat = f.decodeStrategy {
            if f.isOptional || f.defaultExpr != nil {
                let opt = "try c.decodeIfPresentWithStrategy(\(vi), using: \(strat))"
                return f.defaultExpr.map { "(\(opt)) ?? (\($0))" } ?? opt
            }
            return "try c.decodeWithStrategy(\(vi), \(keyLit), using: \(strat))"
        }
        if f.isOptional || f.defaultExpr != nil {
            let opt = decodeOptExpr("c", f.wrappedType, vi)
            return f.defaultExpr.map { "(\(opt)) ?? (\($0))" } ?? opt
        }
        return decodeReqExpr("c", f.fullType, f.wrappedType, vi, keyLit)
    }

    private static func decodeOptExpr(_ cur: String, _ wrapped: String, _ vi: String) -> String {
        if ModelExtract.isIntegerType(wrapped) { return "\(cur).integerIfPresentAt(\(vi), \(wrapped).self)" }
        if let kind = ScalarKind(rawValue: wrapped) { return "\(cur).\(scalarMethod(kind, optional: true))(\(vi))" }
        return "try \(cur).decodeIfPresentAt(\(wrapped).self, \(vi))"
    }

    private static func decodeReqExpr(
        _ cur: String,
        _ fullType: String,
        _ wrapped: String,
        _ vi: String,
        _ keyLit: String
    ) -> String {
        if ModelExtract.isIntegerType(wrapped) { return "try \(cur).integerAt(\(vi), \(keyLit), \(wrapped).self)" }
        if let kind = ScalarKind(rawValue: wrapped) {
            return "try \(cur).\(scalarMethod(kind, optional: false))(\(vi), \(keyLit))"
        }
        return "try \(cur).decodeAt(\(fullType).self, \(vi), \(keyLit))"
    }
}
