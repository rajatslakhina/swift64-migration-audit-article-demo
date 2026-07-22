import Foundation

/// Bundled sample snippets the demo app audits, modeled on the kinds of
/// files a real strict-concurrency migration meets: a legacy singleton,
/// a GCD-era networking layer, and an already-migrated actor.
public enum SampleCorpus {
    public static let units: [(name: String, source: String)] = [
        (
            name: "LegacySessionManager.swift",
            source: """
            final class SessionManager: @unchecked Sendable {
                static var shared = SessionManager()
                private var token: String?

                func refresh() {
                    DispatchQueue.global().async {
                        // network call...
                        DispatchQueue.main.async {
                            self.token = "refreshed"
                        }
                    }
                }
            }
            """
        ),
        (
            name: "FeedLoader.swift",
            source: """
            struct FeedLoader {
                func load() {
                    Task {
                        let items = try await fetch()
                        await MainActor.run { render(items) }
                    }
                }

                func prefetch() {
                    Task.detached(priority: .background) {
                        _ = try? await self.fetch()
                    }
                }

                func fetch() async throws -> [String] { [] }
                @MainActor func render(_ items: [String]) {}
            }
            """
        ),
        (
            name: "ProfileStore.swift",
            source: """
            actor ProfileStore {
                private var cache: [String: String] = [:]

                func profile(for id: String) -> String? {
                    cache[id]
                }

                func update(id: String, value: String) {
                    cache[id] = value
                }
            }
            """
        )
    ]
}
