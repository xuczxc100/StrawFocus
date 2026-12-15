import AppIntents
import Foundation

// The label is user-configured per Focus. nil means unconfigured/default, NOT necessarily Focus off.
struct StrawFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "StrawFocus Mode"
    static let description = IntentDescription("Associate this Focus with a label displayed in StrawFocus.")
    @Parameter(title: "Mode label")
    var modeLabel: String?
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(modeLabel ?? "Not configured")")
    }
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .strawFocusFilterChanged, object: nil)
        return .result()
    }
}
extension Notification.Name {
    static let strawFocusFilterChanged = Notification.Name("StrawFocus.filterChanged")
}
struct ReadFocusFilterIntent: AppIntent {
    static let title: LocalizedStringResource = "Read Focus Filter"
    static let description = IntentDescription("Read the currently configured StrawFocus Focus Filter label. An empty result is not proof that Focus is off.")
    static let openAppWhenRun = false
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let filter = try await StrawFocusFilter.current
        return .result(value: filter.modeLabel ?? "")
    }
}
