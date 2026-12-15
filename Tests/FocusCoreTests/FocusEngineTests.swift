import Foundation
import XCTest
@testable import FocusCore
final class FocusEngineTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    private func date(_ hour: Int, _ minute: Int = 0, day: Int = 14) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))! }
    func testBoundaries() {
        let c = Configuration()
        XCTAssertEqual(FocusEngine.resolve(c, at: date(7,59), calendar: calendar).mode, "勿擾")
        XCTAssertEqual(FocusEngine.resolve(c, at: date(8), calendar: calendar).mode, "學校")
        XCTAssertEqual(FocusEngine.resolve(c, at: date(20), calendar: calendar).mode, "勿擾")
        XCTAssertEqual(FocusEngine.nextChange(c, after: date(7,59), calendar: calendar), date(8))
    }
    func testOverrideExpires() {
        let c = Configuration(override: Override(mode: "勿擾", until: date(8)))
        XCTAssertEqual(FocusEngine.resolve(c, at: date(7,59), calendar: calendar).mode, "勿擾")
        XCTAssertEqual(FocusEngine.resolve(c, at: date(8), calendar: calendar).mode, "學校")
    }
    func testCrossMidnight() {
        let r = Rule(mode: "睡眠", start: 1320, end: 420, days: [2])
        XCTAssertTrue(r.matches(minute: 1380, weekday: 2))
        XCTAssertTrue(r.matches(minute: 360, weekday: 3))
        XCTAssertFalse(r.matches(minute: 360, weekday: 2))
        XCTAssertFalse(r.matches(minute: 420, weekday: 3))
    }
    func testPriorityAndDisabled() {
        let c = Configuration(rules: [Rule(mode: "A", start: 0, end: 0), Rule(mode: "B", start: 0, end: 0, priority: 80), Rule(mode: "C", start: 0, end: 0, priority: 99, enabled: false)])
        XCTAssertEqual(FocusEngine.resolve(c, at: date(12), calendar: calendar).mode, "B")
    }
    func testNoFallback() { XCTAssertNil(FocusEngine.resolve(Configuration(rules: [], fallback: nil), at: date(12), calendar: calendar).mode) }
}
