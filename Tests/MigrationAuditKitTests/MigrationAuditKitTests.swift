import XCTest
@testable import MigrationAuditKit

final class RuleDetectionTests: XCTestCase {
    let scanner = SourceScanner()

    func testDetectsUncheckedSendable() {
        let report = scanner.audit(
            source: "final class Cache: @unchecked Sendable {}",
            unitName: "t"
        )
        XCTAssertEqual(report.findings.map(\.ruleID), ["unchecked-sendable"])
        XCTAssertEqual(report.findings.first?.severity, .blocker)
        XCTAssertEqual(report.findings.first?.line, 1)
    }

    func testDetectsNonisolatedUnsafe() {
        let report = scanner.audit(
            source: "nonisolated(unsafe) static let shared = Thing()",
            unitName: "t"
        )
        XCTAssertEqual(report.findings.map(\.ruleID), ["nonisolated-unsafe"])
    }

    func testDetectsUnstructuredTaskSpawns() {
        let source = """
        Task { await work() }
        Task(priority: .background) { await work() }
        Task.detached { await work() }
        """
        let report = scanner.audit(source: source, unitName: "t")
        XCTAssertEqual(report.findings.count, 3)
        XCTAssertTrue(report.findings.allSatisfy { $0.ruleID == "unstructured-task" })
        XCTAssertEqual(report.findings.map(\.line), [1, 2, 3])
    }

    func testDoesNotFlagTaskTypeAnnotation() {
        let report = scanner.audit(
            source: "let handle: Task<Void, Never>? = nil",
            unitName: "t"
        )
        XCTAssertTrue(report.findings.isEmpty)
    }

    func testDetectsDispatchAndStaticVar() {
        let source = """
        static var counter = 0
        DispatchQueue.main.async { }
        """
        let report = scanner.audit(source: source, unitName: "t")
        XCTAssertEqual(
            Set(report.findings.map(\.ruleID)),
            ["global-mutable-state", "legacy-dispatch"]
        )
    }

    func testStaticLetIsNotFlagged() {
        let report = scanner.audit(source: "static let shared = Thing()", unitName: "t")
        XCTAssertTrue(report.findings.isEmpty)
    }
}

final class CommentStrippingTests: XCTestCase {
    let scanner = SourceScanner()

    func testLineCommentIsIgnored() {
        let report = scanner.audit(
            source: "// Task.detached { } — commented out",
            unitName: "t"
        )
        XCTAssertTrue(report.findings.isEmpty)
    }

    func testBlockCommentSpanningLinesIsIgnored() {
        let source = """
        /*
        final class X: @unchecked Sendable {}
        DispatchQueue.main.async {}
        */
        let ok = true
        """
        let report = scanner.audit(source: source, unitName: "t")
        XCTAssertTrue(report.findings.isEmpty)
        XCTAssertEqual(report.scannedLineCount, 5, "line count must be preserved for accurate line numbers")
    }

    func testCodeAfterBlockCommentOnSameLineIsScanned() {
        let report = scanner.audit(
            source: "/* legacy */ DispatchQueue.main.async {}",
            unitName: "t"
        )
        XCTAssertEqual(report.findings.map(\.ruleID), ["legacy-dispatch"])
    }
}

final class ReportScoringTests: XCTestCase {
    func testEmptySourceScoresPerfect() {
        let report = SourceScanner().audit(source: "", unitName: "empty")
        XCTAssertEqual(report.readinessScore, 100)
        XCTAssertEqual(report.debtScore, 0)
    }

    func testZeroLineReportGuardsDivisionByZero() {
        let report = AuditReport(unitName: "t", findings: [], scannedLineCount: 0)
        XCTAssertEqual(report.readinessScore, 100)
    }

    func testNegativeLineCountIsClamped() {
        let report = AuditReport(unitName: "t", findings: [], scannedLineCount: -5)
        XCTAssertEqual(report.scannedLineCount, 0)
        XCTAssertEqual(report.readinessScore, 100)
    }

    func testScoreClampsToZeroUnderHeavyDebt() {
        // 4 blockers in 4 lines = density 5.0, far past the 0.25 clamp point.
        let source = """
        final class A: @unchecked Sendable {}
        final class B: @unchecked Sendable {}
        final class C: @unchecked Sendable {}
        final class D: @unchecked Sendable {}
        """
        let report = SourceScanner().audit(source: source, unitName: "t")
        XCTAssertEqual(report.readinessScore, 0)
    }

    func testCleanActorScoresPerfect() {
        let cleanUnit = SampleCorpus.units.first { $0.name == "ProfileStore.swift" }
        XCTAssertNotNil(cleanUnit)
        guard let cleanUnit else { return }
        let report = SourceScanner().audit(source: cleanUnit.source, unitName: cleanUnit.name)
        XCTAssertTrue(report.findings.isEmpty)
        XCTAssertEqual(report.readinessScore, 100)
    }

    func testSampleCorpusOrderingAndGrouping() {
        let reports = SourceScanner().audit(units: SampleCorpus.units)
        XCTAssertEqual(reports.count, 3)
        // Legacy singleton must score worst; migrated actor must score best.
        XCTAssertNotNil(reports.first)
        XCTAssertNotNil(reports.last)
        guard let legacy = reports.first, let clean = reports.last else { return }
        XCTAssertLessThan(legacy.readinessScore, clean.readinessScore)
        // Grouping puts blockers before warnings.
        if let firstGroup = legacy.findingsByRule.first,
           let firstFinding = firstGroup.findings.first {
            XCTAssertEqual(firstFinding.severity, .blocker)
        } else {
            XCTFail("expected grouped findings for the legacy unit")
        }
    }

    func testFindingEqualityIgnoresID() {
        let a = AuditFinding(ruleID: "r", message: "m", severity: .warning, line: 1, excerpt: "x")
        let b = AuditFinding(ruleID: "r", message: "m", severity: .warning, line: 1, excerpt: "x")
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a.id, b.id)
    }
}
