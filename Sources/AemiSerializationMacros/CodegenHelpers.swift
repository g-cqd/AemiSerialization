import AemiMacroSupport

enum CodegenHelpers {
    /// Joins case/field key match expressions for an `if` / `else if` branch.
    static func matchCondition(varName: String, primary: String, aliases: [String], intKey: Int? = nil) -> String {
        var parts = ([primary] + aliases).map { "\(varName).matches(\(SwiftSource.stringLiteral($0)))" }
        if let intKey { parts.append("\(varName).matchesInt(\(intKey))") }
        return parts.joined(separator: " || ")
    }

    /// Formats an `if`/`else if`/`else` chain over enum cases with caller-supplied arm bodies.
    static func enumSwitchBranches(
        cases: [EnumCaseSpec],
        keyVar: String,
        bodyForCase: (EnumCaseSpec) -> String,
        unknownBranch: String
    ) -> String {
        var lines: [String] = []
        for (idx, c) in cases.enumerated() {
            let cond = matchCondition(varName: keyVar, primary: c.key, aliases: c.aliases)
            let head = idx == 0 ? "if \(cond) {" : "} else if \(cond) {"
            lines.append("\(head)\n            \(bodyForCase(c))")
        }
        lines.append("} else {\n            \(unknownBranch)\n        }")
        return lines.joined(separator: "\n        ")
    }

    /// Formats `switch self` enum encoding arms with caller-supplied unit and payload formatters.
    static func enumEncodeArms(
        cases: [EnumCaseSpec],
        unitArm: (EnumCaseSpec) -> String,
        payloadArm: (EnumCaseSpec, String) -> String
    ) -> String {
        cases.map { c in
            if c.params.isEmpty {
                return "case .\(c.name): \(unitArm(c))"
            }
            let bindings = c.params.indices.map { "let __p_\($0)" }.joined(separator: ", ")
            return "case .\(c.name)(\(bindings)):\n            \(payloadArm(c, bindings))"
        }
        .joined(separator: "\n        ")
    }

    /// Emits ordered optional/required field statements with automatic leading-optional tracking.
    static func orderedFieldStmts(
        count: Int,
        firstIsOptional: Bool,
        flagVar: String,
        initFlag: String,
        emitItem: (_ index: Int, _ trackedFirst: Bool) -> String
    ) -> [String] {
        let track = firstIsOptional && count > 1
        var stmts: [String] = track ? [initFlag] : []
        for idx in 0 ..< count {
            stmts.append(emitItem(idx, track))
        }
        return stmts
    }
}
