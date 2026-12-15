import Foundation
import XCTest
@testable import FocusCore

final class HierarchyTests: XCTestCase {
    let t = Date(timeIntervalSince1970: 1000)
    func testCloseReturnsToBaseEvenWhileScheduleActive() {
        var s = SyncState()
        XCTAssertEqual(s.handle(.native, actual: "B", desired: "A", at: t, fallbackOnClose: true, fallback: "DND"), FocusWire.noChange)
        XCTAssertEqual(s.handle(.native, actual: nil, desired: "A", at: t.addingTimeInterval(10), fallbackOnClose: true, fallback: "DND"), "DND")
        XCTAssertEqual(s.effectiveDecision(Configuration(rules: [Rule(mode: "A", start: 0, end: 0)], fallback: "DND"), at: t).mode, "DND")
        s.report("DND", at: t.addingTimeInterval(11))
        XCTAssertEqual(s.handle(.schedule, actual: "DND", desired: "A", at: t.addingTimeInterval(60), fallbackOnClose: true, fallback: "DND"), "A")
        XCTAssertEqual(s.fallbackHold, false)
    }
    func testDirectNativeTransitionDoesNotReturnToBase() {
        var s = SyncState()
        _ = s.handle(.native, actual: "A", desired: "A", at: t, fallbackOnClose: true, fallback: "DND")
        XCTAssertEqual(s.handle(.native, actual: "B", desired: "A", at: t.addingTimeInterval(2), fallbackOnClose: true, fallback: "DND"), FocusWire.noChange)
        XCTAssertNotEqual(s.fallbackHold, true)
    }
    func testAppTransitionTransientOffIsIgnored() {
        var s = SyncState()
        XCTAssertEqual(s.handle(.app, actual: "DND", desired: "A", at: t), "A")
        XCTAssertEqual(s.handle(.native, actual: nil, desired: "A", at: t.addingTimeInterval(1), fallbackOnClose: true, fallback: "DND"), FocusWire.noChange)
        XCTAssertNotEqual(s.fallbackHold, true)
    }
    func testLegacyConfigurationPreservesFallback() throws {
        let legacy = Data(#"{"rules":[],"fallback":"個人"}"#.utf8)
        let config = try JSONDecoder().decode(Configuration.self, from: legacy)
        XCTAssertEqual(config.fallback, "個人")
        XCTAssertNil(config.restoreScheduleOnClose)
        XCTAssertEqual(Configuration().fallback, "勿擾")
    }
}
