import AppIntents
import FocusCore

struct CalculateFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Calculate Focus"
    static let description = IntentDescription("Return the intended Focus mode name. Use Reconcile Focus for duplicate protection and confirmation.")
    static let openAppWhenRun = false
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: FocusWire.encode(NativeSyncStore.load().effectiveDecision(ConfigStore.load()).mode))
    }
}
struct ReportNativeFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Report Native Focus"
    static let description = IntentDescription("Record the actual Focus from Get Current Focus. Pass its name, or __OFF__ if no Focus is active. Does not switch modes.")
    static let openAppWhenRun = false
    @Parameter(title: "Actual Focus Name") var mode: String
    func perform() async throws -> some IntentResult {
        try await NativeSyncBridge.shared.report(mode)
        return .result()
    }
}
struct ReconcileFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Reconcile Focus"
    static let description = IntentDescription("Pass the actual Focus name or __OFF__. Returns the desired name, __OFF__, or __NO_CHANGE__. Apply the result using Set Focus and report the actual state afterwards.")
    static let openAppWhenRun = false
    @Parameter(title: "Actual Focus Name") var mode: String
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: try await NativeSyncBridge.shared.reconcile(mode))
    }
}
struct HandleFocusBridgeIntent: AppIntent {
    static let title: LocalizedStringResource = "Handle Focus Bridge Event"
    static let description = IntentDescription("Pass trigger app, native, schedule, observe, or verification input from the app and the actual Focus name (__OFF__ if none). Returns target name, __OFF__, or __NO_CHANGE__. Apply only a real target, then report the actual state.")
    static let openAppWhenRun = false
    @Parameter(title: "Trigger") var trigger: String
    @Parameter(title: "Actual Focus Name") var mode: String
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        if let token = BridgeInstallation.verificationToken(trigger) {
            return .result(value: try await NativeSyncBridge.shared.verify(token, value: mode))
        }
        guard let event = BridgeTrigger(rawValue: trigger.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) else { throw SyncError.invalidTrigger }
        return .result(value: try await NativeSyncBridge.shared.handle(event, value: mode))
    }
}
struct StrawFocusShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CalculateFocusIntent(), phrases: ["Calculate focus with \(.applicationName)"], shortTitle: "Calculate Focus", systemImageName: "moon.fill")
        AppShortcut(intent: ReadFocusFilterIntent(), phrases: ["Read focus filter with \(.applicationName)"], shortTitle: "Read Focus Filter", systemImageName: "arrow.clockwise")
    }
}
