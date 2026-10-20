import Foundation
import Network

/// Network reachability from `NWPathMonitor`.
final class Connectivity: @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let lock = NSLock()
    private var online = true
    var onChange: (@Sendable (Bool) -> Void)?

    var isOnline: Bool { lock.withLock { online } }

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let value = path.status == .satisfied
            let changed = self.lock.withLock {
                defer { self.online = value }
                return self.online != value
            }
            if changed { self.onChange?(value) }
        }
        monitor.start(queue: DispatchQueue(label: "se.niska.dayblink.connectivity"))
    }

    deinit { monitor.cancel() }
}
