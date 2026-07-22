import Foundation

/// Scans Swift source text line-by-line against a rule set and produces an
/// `AuditReport`. Deliberately lightweight: this is a triage instrument for
/// sizing migration debt, not a compiler. It strips line comments and
/// block comments before matching so commented-out code doesn't count as debt.
public struct SourceScanner: Sendable {
    public let rules: [any AuditRule]

    public init(rules: [any AuditRule] = AuditRules.standard) {
        self.rules = rules
    }

    /// Audits a single source unit. `unitName` is a label for the report
    /// (file name, snippet title, module name).
    public func audit(source: String, unitName: String) -> AuditReport {
        let lines = stripComments(from: source)
        var findings: [AuditFinding] = []
        for (index, rawLine) in lines.enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            for rule in rules where rule.matches(line: line) {
                findings.append(
                    AuditFinding(
                        ruleID: rule.id,
                        message: rule.rationale,
                        severity: rule.severity,
                        line: index + 1,
                        excerpt: String(line.prefix(120))
                    )
                )
            }
        }
        return AuditReport(unitName: unitName, findings: findings, scannedLineCount: lines.count)
    }

    /// Audits several named units and returns reports in input order.
    public func audit(units: [(name: String, source: String)]) -> [AuditReport] {
        units.map { audit(source: $0.source, unitName: $0.name) }
    }

    /// Returns the source split into lines with `//` line comments and
    /// `/* ... */` block comments blanked out (line count is preserved so
    /// finding line numbers stay accurate). String literals are not parsed;
    /// a `//` inside a string literal is treated as a comment start — an
    /// accepted false-negative trade-off for a triage tool.
    func stripComments(from source: String) -> [String] {
        var result: [String] = []
        var inBlockComment = false
        for rawLine in source.components(separatedBy: .newlines) {
            var out = ""
            var i = rawLine.startIndex
            while i < rawLine.endIndex {
                if inBlockComment {
                    if rawLine[i...].hasPrefix("*/"),
                       let next = rawLine.index(i, offsetBy: 2, limitedBy: rawLine.endIndex) {
                        inBlockComment = false
                        i = next
                    } else {
                        i = rawLine.index(after: i)
                    }
                } else if rawLine[i...].hasPrefix("/*") {
                    inBlockComment = true
                    i = rawLine.index(i, offsetBy: 2, limitedBy: rawLine.endIndex) ?? rawLine.endIndex
                } else if rawLine[i...].hasPrefix("//") {
                    break
                } else {
                    out.append(rawLine[i])
                    i = rawLine.index(after: i)
                }
            }
            result.append(out)
        }
        return result
    }
}
