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
    public var errorDescription: String? { "Use the actual Focus name, or __OFF__ if no Focus is active." }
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
    public init() {}
    public mutating func report(_ mode: String?, at now: Date) {
        if let previous = observation, previous.observedAt > now { return }
        observation = NativeObservation(mode: mode, observedAt: now)
        if let request = pending, now >= request.requestedAt, request.mode == mode {
            lastConfirmedAt = now
            pending = nil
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
    public func reconcile(_ value: String, now: Date = .now) throws -> String {
        var state = NativeSyncStore.load()
        let result = state.reconcile(actual: try FocusWire.decode(value), desired: FocusEngine.resolve(ConfigStore.load(), at: now).mode, at: now)
        try NativeSyncStore.save(state)
        return result
    }
}
