import Foundation

/// A migration-debt pattern the auditor knows how to detect in a single
/// (comment-stripped) line of Swift source.
public protocol AuditRule: Sendable {
    /// Stable identifier, e.g. "unchecked-sendable".
    var id: String { get }
    var severity: AuditSeverity { get }
    /// Human-readable explanation of why this pattern is migration debt.
    var rationale: String { get }
    /// Returns true when the pattern occurs in `line` (comments already stripped).
    func matches(line: String) -> Bool
}

/// `@unchecked Sendable` silences the exact analysis a strict-concurrency
/// migration exists to enable. Every occurrence is a data-race blind spot
/// that must be either justified in review or replaced.
public struct UncheckedSendableRule: AuditRule {
    public let id = "unchecked-sendable"
    public let severity = AuditSeverity.blocker
    public let rationale = "`@unchecked Sendable` opts a type out of compiler data-race checking; each use is an unreviewed race waiting for load."
    public init() {}
    public func matches(line: String) -> Bool {
        line.contains("@unchecked") && line.contains("Sendable")
    }
}

/// `nonisolated(unsafe)` is the per-declaration version of the same blind spot.
public struct NonisolatedUnsafeRule: AuditRule {
    public let id = "nonisolated-unsafe"
    public let severity = AuditSeverity.blocker
    public let rationale = "`nonisolated(unsafe)` disables isolation checking for a declaration; safe only with an external synchronization story the compiler can't see."
    public init() {}
    public func matches(line: String) -> Bool {
        line.contains("nonisolated(unsafe)")
    }
}

/// Unstructured `Task {}`/`Task.detached` escapes structured concurrency:
/// no automatic cancellation propagation, easy actor-isolation surprises.
public struct UnstructuredTaskRule: AuditRule {
    public let id = "unstructured-task"
    public let severity = AuditSeverity.warning
    public let rationale = "Unstructured tasks skip cancellation propagation and make isolation harder to reason about; prefer structured `async let`/task groups, or document the lifetime."
    public init() {}
    public func matches(line: String) -> Bool {
        if line.contains("Task.detached") { return true }
        // Match `Task {` and `Task(priority:` spawn sites, not the type name in
        // e.g. `let t: Task<Void, Never>`.
        if line.range(of: #"\bTask\s*\{"#, options: .regularExpression) != nil { return true }
        if line.range(of: #"\bTask\s*\(priority"#, options: .regularExpression) != nil { return true }
        return false
    }
}

/// GCD calls in code that is otherwise migrating to Swift Concurrency are
/// the seam where the two worlds meet — each one needs an explicit decision.
public struct LegacyDispatchRule: AuditRule {
    public let id = "legacy-dispatch"
    public let severity = AuditSeverity.warning
    public let rationale = "DispatchQueue usage inside a strict-concurrency migration is a boundary that needs an explicit bridging decision (executor, actor, or documented exemption)."
    public init() {}
    public func matches(line: String) -> Bool {
        line.contains("DispatchQueue.")
    }
}

/// Top-level or `static var` mutable state is the classic shared-mutable-state
/// hazard strict concurrency will flag first.
public struct GlobalMutableStateRule: AuditRule {
    public let id = "global-mutable-state"
    public let severity = AuditSeverity.warning
    public let rationale = "Global/static mutable state is shared across isolation domains; strict concurrency will require isolation, immutability, or an explicit unsafe opt-out."
    public init() {}
    public func matches(line: String) -> Bool {
        line.range(of: #"\bstatic\s+var\b"#, options: .regularExpression) != nil
    }
}

/// The default rule set, ordered blockers-first.
public enum AuditRules {
    public static var standard: [any AuditRule] {
        [
            UncheckedSendableRule(),
            NonisolatedUnsafeRule(),
            UnstructuredTaskRule(),
            LegacyDispatchRule(),
            GlobalMutableStateRule()
        ]
    }
}
