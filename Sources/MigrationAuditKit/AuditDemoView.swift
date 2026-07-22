#if canImport(SwiftUI)
import SwiftUI

/// The demo app's root view: audits the bundled sample corpus with the
/// standard rule set and renders per-file readiness scores and findings.
public struct AuditDemoView: View {
    private let reports: [AuditReport]

    public init(reports: [AuditReport]? = nil) {
        if let reports {
            self.reports = reports
        } else {
            let scanner = SourceScanner()
            self.reports = scanner.audit(units: SampleCorpus.units)
        }
    }

    public var body: some View {
        NavigationStack {
            List {
                ForEach(reports, id: \.unitName) { report in
                    Section {
                        scoreRow(for: report)
                        ForEach(report.findings) { finding in
                            findingRow(finding)
                        }
                        if report.findings.isEmpty {
                            Label("No migration debt detected", systemImage: "checkmark.seal")
                                .foregroundStyle(.green)
                        }
                    } header: {
                        Text(report.unitName)
                    }
                }
            }
            .navigationTitle("Migration Audit")
        }
    }

    private func scoreRow(for report: AuditReport) -> some View {
        HStack {
            Text("Readiness")
            Spacer()
            Text("\(report.readinessScore)/100")
                .bold()
                .foregroundStyle(color(forScore: report.readinessScore))
        }
    }

    private func findingRow(_ finding: AuditFinding) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: icon(for: finding.severity))
                    .foregroundStyle(color(for: finding.severity))
                Text(finding.ruleID)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("L\(finding.line)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            Text(finding.excerpt)
                .font(.caption.monospaced())
                .lineLimit(2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private func icon(for severity: AuditSeverity) -> String {
        switch severity {
        case .blocker: "exclamationmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .advisory: "info.circle"
        }
    }

    private func color(for severity: AuditSeverity) -> Color {
        switch severity {
        case .blocker: .red
        case .warning: .orange
        case .advisory: .blue
        }
    }

    private func color(forScore score: Int) -> Color {
        switch score {
        case ..<40: .red
        case ..<75: .orange
        default: .green
        }
    }
}
#endif
