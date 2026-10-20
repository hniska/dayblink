@preconcurrency import AppAuth
import AppKit

/// Opens the authorization request in the default browser.
/// (`OIDExternalUserAgentMac` with a window uses `ASWebAuthenticationSession`; without a window it is deprecated.)
final class SystemBrowserUserAgent: NSObject, OIDExternalUserAgent {
    func present(_ request: any OIDExternalUserAgentRequest, session: any OIDExternalUserAgentSession) -> Bool {
        NSWorkspace.shared.open(request.externalUserAgentRequestURL())
    }

    func dismiss(animated: Bool, completion: @escaping () -> Void) {
        completion()
    }
}
