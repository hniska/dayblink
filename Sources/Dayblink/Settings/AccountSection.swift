import SwiftUI

struct AccountSection: View {
    let repository: any AgendaRepository
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        Form {
            switch repository.account {
            case let .signedIn(email):
                LabeledContent("Google account", value: email)
                    .accessibilityIdentifier("accountEmail")
                Button("Disconnect and Clear Cache", role: .destructive) { run { await repository.signOut() } }
                    .accessibilityIdentifier("disconnectGoogle")
                Text("Revokes access, deletes the sign-in from the Keychain, and deletes cached events and tasks.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            case .signingIn:
                HStack {
                    ProgressView().controlSize(.small)
                    Text("Waiting for the browser…")
                }
            case let .signedOut(reason):
                Text(reason == .expired
                     ? "Google sign-in expired. Reconnect to continue."
                     : reason == .missingScopes
                     ? "Dayblink needs access to Calendar and Tasks. Allow both on the Google consent screen."
                     : "Connect your Google account (Gmail or Google Workspace). Dayblink reads your calendars and reads and changes your tasks.")
                    .foregroundStyle(.secondary)
                Button(reason == .expired ? "Reconnect Google" : "Connect Google Account") {
                    run { try await repository.signIn() }
                }
                .accessibilityIdentifier("connectGoogle")
            }
            if let error {
                Text(error).foregroundStyle(.red).font(.callout)
            }
        }
        .formStyle(.grouped)
        .disabled(busy)
    }

    private func run(_ action: @escaping () async throws -> Void) {
        busy = true
        error = nil
        Task {
            do { try await action() } catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}
