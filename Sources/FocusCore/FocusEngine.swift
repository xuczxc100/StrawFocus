import Foundation

public struct Rule: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var mode: String
    public var start: Int
    public var end: Int
    public var days: Set<Int>
    public var priority: Int
    public var enabled: Bool
    public init(mode: String, start: Int, end: Int, days: Set<Int> = Set(1...7), priority: Int = 60, enabled: Bool = true) {
        self.mode = mode; self.start = start; self.end = end; self.days = days; self.priority = priority; self.enabled = enabled
    }
    public func matches(minute: Int, weekday: Int) -> Bool {
        guard enabled, (0..<1440).contains(start), (0..<1440).contains(end), (0..<1440).contains(minute), (1...7).contains(weekday) else { return false }
        if start == end { return days.contains(weekday) }
        if start < end { return days.contains(weekday) && minute >= start && minute < end }
        let previous = weekday == 1 ? 7 : weekday - 1
        return (days.contains(weekday) && minute >= start) || (days.contains(previous) && minute < end)
    }
}
public struct Override: Codable, Equatable, Sendable {
    public var mode: String
    public var until: Date
    public init(mode: String, until: Date) { self.mode = mode; self.until = until }
}
public struct Configuration: Codable, Equatable, Sendable {
    public var rules: [Rule]
    public var fallback: String?
    public var override: Override?
    // Optional for decoding pre-v0.7 configurations; nil uses strict fallback.
    public var restoreScheduleOnClose: Bool?
    public init(rules: [Rule] = [Rule(mode: "學校", start: 480, end: 1200)], fallback: String? = "勿擾", override: Override? = nil, restoreScheduleOnClose: Bool = false) { self.rules = rules; self.fallback = fallback; self.override = override; self.restoreScheduleOnClose = restoreScheduleOnClose }
}
public struct Decision: Equatable, Sendable {
    public var mode: String?
    public var source: String
}
public enum FocusEngine {
    public static func resolve(_ config: Configuration, at date: Date = Date(), calendar: Calendar = .current) -> Decision {
        if let manual = config.override, date < manual.until { return Decision(mode: manual.mode, source: "manual") }
        let c = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let matches = config.rules.filter { $0.matches(minute: minute, weekday: c.weekday ?? 1) }.sorted {
            if $0.priority != $1.priority { return $0.priority > $1.priority }
            return $0.id.uuidString < $1.id.uuidString
        }
        if let rule = matches.first { return Decision(mode: rule.mode, source: "schedule") }
        return Decision(mode: config.fallback, source: config.fallback == nil ? "off" : "fallback")
    }
    public static func nextChange(_ config: Configuration, after date: Date = Date(), calendar: Calendar = .current) -> Date? {
        let current = resolve(config, at: date, calendar: calendar).mode
        if let expiry = config.override?.until, expiry > date, resolve(config, at: expiry, calendar: calendar).mode != current {
            return expiry
        }
        let start = calendar.dateInterval(of: .minute, for: date)?.end ?? date.addingTimeInterval(60)
        for i in 0...11520 {
            let candidate = start.addingTimeInterval(Double(i) * 60)
            if resolve(config, at: candidate, calendar: calendar).mode != current { return candidate }
        }
        return nil
    }
}
public enum ConfigStore {
    private static let key = "StrawFocus.configuration.v1"
    public static func load() -> Configuration {
        guard let data = UserDefaults.standard.data(forKey: key), let config = try? JSONDecoder().decode(Configuration.self, from: data) else { return Configuration() }
        return config
    }
    public static func save(_ config: Configuration) throws {
        UserDefaults.standard.set(try JSONEncoder().encode(config), forKey: key)
    }
}
