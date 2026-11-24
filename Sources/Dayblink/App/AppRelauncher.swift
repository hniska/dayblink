import AppKit
import OSLog

private let log = Logger(subsystem: "se.niska.dayblink", category: "app")

/// Quits Dayblink and starts it again.
///
/// A small shell process waits until this process has quit, then opens the app again. So two
/// copies never run at the same time (they would both register the global keyboard shortcut
/// and the menu bar icon).
///
/// macOS does not give launch arguments to an app that a sandboxed app opens. So the arguments
/// (for example `-useMockData YES`) go through UserDefaults: `relaunch()` saves them, and the
/// new process applies them once at startup.
enum AppRelauncher {
    static let savedArgumentsKey = "relaunchArguments"

    /// Arguments for `/bin/sh`. The script waits at most 10 seconds for the old process.
    static func shellArguments(pid: Int32, bundlePath: String) -> [String] {
        let script = """
        pid="$1"; app="$2"
        i=0
        while /bin/kill -0 "$pid" 2>/dev/null && [ "$i" -lt 100 ]; do /bin/sleep 0.1; i=$((i + 1)); done
        exec /usr/bin/open -n "$app"
        """
        return ["-c", script, "dayblink-relaunch", String(pid), bundlePath]
    }

    @MainActor
    static func relaunch(defaults: UserDefaults = .standard) {
        saveArguments(Array(ProcessInfo.processInfo.arguments.dropFirst()), to: defaults)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = shellArguments(pid: ProcessInfo.processInfo.processIdentifier, bundlePath: Bundle.main.bundlePath)
        do {
            try process.run()
        } catch {
            defaults.removeObject(forKey: savedArgumentsKey)
            log.error("relaunch failed: \(error.localizedDescription, privacy: .public)")
            return
        }
        NSApp.terminate(nil)
    }

    static func saveArguments(_ arguments: [String], to defaults: UserDefaults) {
        guard !arguments.isEmpty else { return }
        defaults.set(arguments, forKey: savedArgumentsKey)
    }

    /// Call once at startup, before other code reads UserDefaults. The values have the same
    /// effect as launch arguments, but settings that the user saved stay stronger.
    static func applySavedArguments(_ defaults: UserDefaults = .standard) {
        guard let arguments = defaults.stringArray(forKey: savedArgumentsKey) else { return }
        defaults.removeObject(forKey: savedArgumentsKey)
        var values: [String: Any] = [:]
        var i = arguments.startIndex
        while i < arguments.endIndex {
            let argument = arguments[i]
            let next = arguments.index(after: i)
            if argument.hasPrefix("-"), argument.count > 1, next < arguments.endIndex {
                values[String(argument.dropFirst())] = arguments[next]
                i = arguments.index(after: next)
            } else {
                i = next
            }
        }
        defaults.register(defaults: values)
    }
}
