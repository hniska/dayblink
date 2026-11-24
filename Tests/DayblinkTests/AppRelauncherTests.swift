import Foundation
import Testing
@testable import Dayblink

struct AppRelauncherTests {
    private func makeDefaults() -> UserDefaults {
        let name = "AppRelauncherTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func savedArgumentsApplyOnceAfterRestart() {
        let defaults = makeDefaults()
        AppRelauncher.saveArguments(["-useMockData", "YES", "-mockScenario", "normal", "-NSDocumentRevisionsDebugMode", "YES"], to: defaults)

        AppRelauncher.applySavedArguments(defaults)
        #expect(defaults.bool(forKey: "useMockData"))
        #expect(defaults.string(forKey: "mockScenario") == "normal")
        // Used only once: the key is gone, so a later normal launch is not affected.
        #expect(defaults.object(forKey: AppRelauncher.savedArgumentsKey) == nil)
    }

    @Test func savedArgumentsDoNotOverrideUserSettings() {
        let defaults = makeDefaults()
        defaults.set(false, forKey: "showMonthCalendar")
        AppRelauncher.saveArguments(["-showMonthCalendar", "YES"], to: defaults)
        AppRelauncher.applySavedArguments(defaults)
        #expect(defaults.bool(forKey: "showMonthCalendar") == false)
    }

    @Test func noArgumentsSavesNothing() {
        let defaults = makeDefaults()
        AppRelauncher.saveArguments([], to: defaults)
        #expect(defaults.object(forKey: AppRelauncher.savedArgumentsKey) == nil)
        AppRelauncher.applySavedArguments(defaults)
    }

    @Test func ignoresValuesWithoutKey() {
        let defaults = makeDefaults()
        AppRelauncher.saveArguments(["stray", "-openPanelOnLaunch", "YES", "-dangling"], to: defaults)
        AppRelauncher.applySavedArguments(defaults)
        #expect(defaults.bool(forKey: "openPanelOnLaunch"))
        #expect(defaults.object(forKey: "stray") == nil)
        #expect(defaults.object(forKey: "dangling") == nil)
    }
}
