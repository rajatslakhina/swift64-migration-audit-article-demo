import SwiftUI
import MigrationAuditKit

/// Entry point for the MigrationAuditKit demo. The whole UI lives in the
/// library's `AuditDemoView` so the app target stays a thin shell.
@main
struct DemoApp: App {
    var body: some Scene {
        WindowGroup {
            AuditDemoView()
        }
    }
}
