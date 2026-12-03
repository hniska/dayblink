import Foundation
import Testing
@testable import Dayblink

struct AuthErrorTests {
    /// The "no client ID" message tells the user where the setup steps are.
    /// The file that it names must exist, so that the hint is not out of date.
    @Test func notConfiguredPointsToExistingSetupDoc() throws {
        let message = try #require(AuthError.notConfigured.errorDescription)
        let match = try #require(message.firstMatch(of: /docs\/[a-z-]+\.md/))
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let doc = repoRoot.appendingPathComponent(String(match.output))
        #expect(FileManager.default.fileExists(atPath: doc.path), "\(doc.path) does not exist")
    }
}
