# MigrationAuditKit — strict-concurrency migration triage for iOS teams

Companion demo for the article **"Swift 6.4 Isn't a Feature Release. It's Apple Telling You to Migrate Now."** **Read the article: [https://medium.com/@er.rajatlakhina/swift-6-4-isnt-a-feature-release-it-s-apple-telling-you-to-migrate-now-af131e93ba26](https://medium.com/@er.rajatlakhina/swift-6-4-isnt-a-feature-release-it-s-apple-telling-you-to-migrate-now-af131e93ba26)**

Swift 6.4's ergonomics refresh — targeted warning suppression, simplified `anyAppleOS` availability, unstructured-task error warnings, and safe stdlib types like SE-0527's `UniqueArray` — reads as one coordinated move: Apple lowering the cost of strict-concurrency adoption right as the iOS 26 SDK submission mandate makes it unavoidable. The lead-level question isn't *whether* to migrate; it's *how to sequence* a migration across a large codebase.

That sequencing decision needs data. **MigrationAuditKit** is a small, deliberately lightweight triage instrument: it scans Swift source for the five patterns that generate most strict-concurrency friction and produces a severity-weighted, size-normalized **readiness score (0–100)** per file — so you can rank modules by debt density and migrate in an order you can defend.

## What it detects

| Rule | Severity | Why it's migration debt |
|------|----------|--------------------------|
| `unchecked-sendable` | Blocker | `@unchecked Sendable` silences the exact analysis the migration exists to enable |
| `nonisolated-unsafe` | Blocker | Per-declaration isolation opt-out with no compiler-visible synchronization story |
| `unstructured-task` | Warning | `Task {}` / `Task.detached` skip cancellation propagation and blur isolation |
| `legacy-dispatch` | Warning | Every `DispatchQueue.` call is a GCD↔concurrency seam needing an explicit bridging decision |
| `global-mutable-state` | Warning | `static var` is the shared-mutable-state hazard strict checking flags first |

## Sample

```swift
let scanner = SourceScanner()                    // standard 5-rule set
let report = scanner.audit(source: source, unitName: "SessionManager.swift")

report.readinessScore   // 0...100, normalized by scanned size (debt density)
report.findingsByRule   // grouped, blockers first
```

The scanner strips `//` and `/* */` comments before matching (preserving line numbers), so commented-out code never counts as debt. It is a triage instrument, not a compiler — the README of every audit should say the same thing this one does.

## The demo app

`Demo/Demo.xcodeproj` is a thin SwiftUI shell around the library's `AuditDemoView`. It audits a bundled three-file sample corpus — a legacy `@unchecked Sendable` singleton, a GCD/Task hybrid loader, and an already-migrated actor — and renders per-file readiness scores with line-level findings.

## How to run it

1. Clone this repo.
2. Open `Demo/Demo.xcodeproj` in Xcode.
3. Pick any iOS Simulator destination and **Build & Run** — no other setup. The library is consumed via a local Swift Package reference to the repo root.

## Verification status (honest)

- `swift build` and `swift test` pass — **16/16 tests** (rule detection incl. the `Task<Void, Never>` type-annotation non-match, comment stripping across multi-line block comments, score clamping at 0 and 100, division-by-zero and negative-line-count guards, corpus ordering) — run on a Swift 6.0.3 Linux toolchain.
- `Demo.xcodeproj/project.pbxproj` is hand-authored (local `XCLocalSwiftPackageReference`, committed `PRODUCT_BUNDLE_IDENTIFIER`, `GENERATE_INFOPLIST_FILE = YES`, shared scheme); brace/paren balance verified by script, scheme XML validated. No Swift Package `.executableTarget` is used anywhere — the runnable app lives only in the `.xcodeproj`.
- **Not verified on a live Simulator this run:** at build time, the automation environment found Xcode occupied by unrelated real work actively running on a device — the safety rule for this pipeline is to never click through someone's live session, so the run-and-screenshot step was skipped rather than risked. The SwiftUI layer got a rigorous manual review instead. If you run it and something's off, an issue is very welcome.

## Article

**[Swift 6.4 Isn't a Feature Release. It's Apple Telling You to Migrate Now.](https://medium.com/@er.rajatlakhina/swift-6-4-isnt-a-feature-release-it-s-apple-telling-you-to-migrate-now-af131e93ba26)** — for the full argument — why 6.4's ergonomics bundle is a migration signal, and how to use debt-density scores to sequence a rollout — see the Medium article this repo accompanies.
