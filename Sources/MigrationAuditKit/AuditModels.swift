import Foundation

/// Severity of a migration finding, weighted by how much friction the
/// pattern adds to a strict-concurrency migration.
public enum AuditSeverity: Int, Sendable, CaseIterable, Comparable {
    /// Style-level debt: worth cleaning up, won't block `-strict-concurrency=complete`.
    case advisory = 1
    /// Will produce warnings under strict concurrency; plan remediation.
    case warning = 3
    /// Actively hides data races from the compiler (e.g. `@unchecked Sendable`).
    case blocker = 5

    public static func < (lhs: AuditSeverity, rhs: AuditSeverity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// A single occurrence of a migration-debt pattern in one line of source.
public struct AuditFinding: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let ruleID: String
    public let message: String
    public let severity: AuditSeverity
    /// 1-based line number in the scanned source.
    public let line: Int
    /// The trimmed source line the finding points at.
    public let excerpt: String

    public init(ruleID: String, message: String, severity: AuditSeverity, line: Int, excerpt: String) {
        self.id = UUID()
        self.ruleID = ruleID
        self.message = message
        self.severity = severity
        self.line = line
        self.excerpt = excerpt
    }

    public static func == (lhs: AuditFinding, rhs: AuditFinding) -> Bool {
        lhs.ruleID == rhs.ruleID && lhs.line == rhs.line && lhs.excerpt == rhs.excerpt
    }
}

/// Aggregated result of auditing one source unit (a file, a snippet, a module).
public struct AuditReport: Sendable {
    public let unitName: String
    public let findings: [AuditFinding]
    public let scannedLineCount: Int

    public init(unitName: String, findings: [AuditFinding], scannedLineCount: Int) {
        self.unitName = unitName
        self.findings = findings
        self.scannedLineCount = max(0, scannedLineCount)
    }

    /// Total severity-weighted debt in this unit.
    public var debtScore: Int {
        findings.reduce(0) { $0 + $1.severity.rawValue }
    }

    /// A 0...100 readiness score. 100 means no detected debt. The score
    /// normalizes by scanned size so a 40-line snippet and a 4,000-line
    /// module are comparable: debt density, not raw debt count.
    public var readinessScore: Int {
        guard scannedLineCount > 0 else { return 100 }
        let density = Double(debtScore) / Double(scannedLineCount)
        // 0 density -> 100. A density of 0.25 (one blocker every 20 lines)
        // or worse clamps to 0.
        let score = 100.0 * Swift.max(0.0, 1.0 - density / 0.25)
        return Int(score.rounded())
    }

    /// Findings grouped by rule, sorted by severity (highest first), then rule ID.
    public var findingsByRule: [(ruleID: String, findings: [AuditFinding])] {
        let grouped = Dictionary(grouping: findings, by: \.ruleID)
        return grouped
            .sorted { a, b in
                let sa = a.value.first?.severity ?? .advisory
                let sb = b.value.first?.severity ?? .advisory
                if sa != sb { return sa > sb }
                return a.key < b.key
            }
            .map { (ruleID: $0.key, findings: $0.value) }
    }
}
