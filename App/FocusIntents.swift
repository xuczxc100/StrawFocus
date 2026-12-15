import AppIntents
import FocusCore

struct CalculateFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Calculate Focus"
    static let description = IntentDescription("Return the intended Focus mode name. The shortcut must apply the system Focus action separately.")
    static let openAppWhenRun = false
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: FocusEngine.resolve(ConfigStore.load()).mode ?? "__OFF__")
    }
}
struct StrawFocusShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CalculateFocusIntent(), phrases: ["Calculate focus with \(.applicationName)"], shortTitle: "Calculate Focus", systemImageName: "moon.fill")
    }
}
