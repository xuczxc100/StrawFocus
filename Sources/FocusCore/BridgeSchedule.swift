import Foundation

public struct BridgeScheduleBoundary: Equatable, Identifiable, Sendable {
    public var minute: Int
    public var days: Set<Int>
    public var id: Int { minute }
}
public enum BridgeSchedule {
    // Calendar weekday numbering: Sunday=1. Overnight end belongs to the following day.
    public static func boundaries(_ config: Configuration) -> [BridgeScheduleBoundary] {
        var grouped: [Int: Set<Int>] = [:]
        for rule in config.rules where rule.enabled && (0..<1440).contains(rule.start) && (0..<1440).contains(rule.end) {
            let days = Set(rule.days.filter { (1...7).contains($0) })
            guard !days.isEmpty else { continue }
            let next = Set(days.map { $0 == 7 ? 1 : $0 + 1 })
            if rule.start == rule.end {
                // All-day rule semantics use calendar day, not start hour.
                grouped[0, default: []].formUnion(days)
                grouped[0, default: []].formUnion(next)
            } else {
                grouped[rule.start, default: []].formUnion(days)
                grouped[rule.end, default: []].formUnion(rule.end < rule.start ? next : days)
            }
        }
        return grouped.keys.sorted().map { BridgeScheduleBoundary(minute: $0, days: grouped[$0] ?? []) }
    }
}
