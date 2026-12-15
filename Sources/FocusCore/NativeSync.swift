import Foundation

public enum FocusWire {
    public static let off = "__OFF__"
    public static let noChange = "__NO_CHANGE__"
    public static func validName(_ name: String) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name != off && name != noChange
    }
    public static func decode(_ value: String) throws -> String? {
        if value == off { return nil }
        guard validName(value) else { throw SyncError.invalidMode }
        return value
    }
    public static func encode(_ mode: String?) -> String { mode ?? off }
}
public enum SyncError: LocalizedError, Sendable {
    case invalidMode
    case invalidTrigger
    public var errorDescription: String? {
        switch self {
        case .invalidMode: return "Use the actual Focus name, or __OFF__ if no Focus is active."
        case .invalidTrigger: return "Use app, native, schedule, or observe."
        }
    }
}
public enum BridgeTrigger: String, Codable, CaseIterable, Sendable {
    case app, native, schedule, observe
}
public struct NativeObservation: Codable, Equatable, Sendable {
    public var mode: String?
    public var observedAt: Date
    public init(mode: String?, observedAt: Date) { self.mode = mode; self.observedAt = observedAt }
    public func isStale(at now: Date, maxAge: TimeInterval = 300) -> Bool {
        now.timeIntervalSince(observedAt) > maxAge || observedAt > now
    }
}
public struct PendingFocus: Codable, Equatable, Sendable {
    public var mode: String?
    public var requestedAt: Date
}
public struct SyncState: Codable, Equatable, Sendable {
    public var observation: NativeObservation?
    public var pending: PendingFocus?
    public var lastConfirmedAt: Date?
    public var lastTrigger: BridgeTrigger?
    public var lastEventAt: Date?
    public var lastVerificationToken: String?
    public var lastVerificationAt: Date?
    // A user closed the upper Focus. Remain at the base until a schedule/app event.
    public var fallbackHold: Bool?
    public func effectiveDecision(_ config: Configuration, at now: Date = .now) -> Decision {
        if fallbackHold == true { return Decision(mode: config.fallback, source: "fallback") }
        return FocusEngine.resolve(config, at: now)
    }
    public init() {}
    public mutating func report(_ mode: String?, at now: Date) {
        if let previous = observation, previous.observedAt > now { return }
        observation = NativeObservation(mode: mode, observedAt: now)
        if let request = pending, now >= request.requestedAt, request.mode == mode {
            lastConfirmedAt = now
            pending = nil
        }
    }
    // Native ON is an external choice; native OFF can restore the active schedule.
    // Never write in response to a transition while our own request is outstanding.
    public mutating func handle(_ trigger: BridgeTrigger, actual: String?, desired: String?, at now: Date, fallbackOnClose: Bool = false, fallback: String? = nil) -> String {
        if let event = lastEventAt, event > now { return FocusWire.noChange }
        lastTrigger = trigger
        lastEventAt = now
        switch trigger {
        case .observe:
            report(actual, at: now)
            return FocusWire.noChange
        case .native:
            let wasPending = pending.map { now.timeIntervalSince($0.requestedAt) >= 0 && now.timeIntervalSince($0.requestedAt) < 30 } ?? false
            let justConfirmed = lastConfirmedAt.map { now.timeIntervalSince($0) >= 0 && now.timeIntervalSince($0) < 5 } ?? false
            report(actual, at: now)
            guard actual == nil, !wasPending, !justConfirmed else { return FocusWire.noChange }
            if fallbackOnClose { fallbackHold = true }
            return reconcile(actual: actual, desired: fallbackOnClose ? fallback : desired, at: now)
        case .app, .schedule:
            fallbackHold = false
            // A genuinely new explicit target supersedes an outstanding request.
            if let request = pending, request.mode != desired { pending = nil }
            return reconcile(actual: actual, desired: desired, at: now)
        }
    }
    public mutating func reconcile(actual: String?, desired: String?, at now: Date, cooldown: TimeInterval = 30) -> String {
        report(actual, at: now)
        if actual == desired { pending = nil; return FocusWire.noChange }
        if let request = pending, now.timeIntervalSince(request.requestedAt) < cooldown, now >= request.requestedAt { return FocusWire.noChange }
        if let desired, !FocusWire.validName(desired) { return FocusWire.noChange }
        pending = PendingFocus(mode: desired, requestedAt: now)
        return FocusWire.encode(desired)
    }
}
public enum NativeSyncStore {
    private static let key = "StrawFocus.nativeSync.v1"
    public static func load() -> SyncState {
        guard let data = UserDefaults.standard.data(forKey: key), let state = try? JSONDecoder().decode(SyncState.self, from: data) else { return SyncState() }
        return state
    }
    public static func save(_ state: SyncState) throws {
        UserDefaults.standard.set(try JSONEncoder().encode(state), forKey: key)
    }
}
// Serialize app-intent updates within this process. Read-only UI does not write observations.
public actor NativeSyncBridge {
    public static let shared = NativeSyncBridge()
    public func report(_ value: String, now: Date = .now) throws {
        var state = NativeSyncStore.load()
        state.report(try FocusWire.decode(value), at: now)
        try NativeSyncStore.save(state)
    }
    public func verify(_ token: String, value: String, now: Date = .now) throws -> String {
        var state = NativeSyncStore.load()
        let actual = try FocusWire.decode(value)
        _ = state.handle(.observe, actual: actual, desired: nil, at: now)
        state.lastVerificationToken = token
        state.lastVerificationAt = now
        try NativeSyncStore.save(state)
        return FocusWire.noChange
    }
    public func handle(_ trigger: BridgeTrigger, value: String, now: Date = .now) throws -> String {
        var state = NativeSyncStore.load()
        let actual = try FocusWire.decode(value)
        var config = ConfigStore.load()
        let desired = FocusEngine.resolve(config, at: now).mode
        let result = state.handle(trigger, actual: actual, desired: desired, at: now, fallbackOnClose: config.restoreScheduleOnClose != true, fallback: config.fallback)
        if trigger == .native, actual == nil, state.fallbackHold == true, result != FocusWire.noChange, config.override != nil {
            config.override = nil
            try ConfigStore.save(config)
        }
        try NativeSyncStore.save(state)
        return result
    }
    public func reconcile(_ value: String, now: Date = .now) throws -> String {
        var state = NativeSyncStore.load()
        state.fallbackHold = false
        let result = state.reconcile(actual: try FocusWire.decode(value), desired: FocusEngine.resolve(ConfigStore.load(), at: now).mode, at: now)
        try NativeSyncStore.save(state)
        return result
    }
}
