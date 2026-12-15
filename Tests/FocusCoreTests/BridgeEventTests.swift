import Foundation
import XCTest
@testable import FocusCore

final class BridgeEventTests: XCTestCase {
    private let t = Date(timeIntervalSince1970: 1000)
    func testAppSwitchAndNativeConfirmation() {
        var s = SyncState()
        XCTAssertEqual(s.handle(.app, actual: "A", desired: "B", at: t), "B")
        XCTAssertEqual(s.handle(.native, actual: nil, desired: "B", at: t.addingTimeInterval(1)), FocusWire.noChange)
        XCTAssertEqual(s.handle(.native, actual: "B", desired: "B", at: t.addingTimeInterval(2)), FocusWire.noChange)
        XCTAssertNil(s.pending)
        XCTAssertEqual(s.lastTrigger, .native)
        XCTAssertEqual(s.observation?.mode, "B")
    }
    func testNativeManualOnThenOffRestores() {
        var s = SyncState()
        XCTAssertEqual(s.handle(.native, actual: "Manual", desired: "Personal", at: t), FocusWire.noChange)
        XCTAssertEqual(s.handle(.native, actual: nil, desired: "Personal", at: t.addingTimeInterval(10)), "Personal")
        XCTAssertEqual(s.handle(.native, actual: nil, desired: "Personal", at: t.addingTimeInterval(11)), FocusWire.noChange)
    }
    func testScheduleTakesOverExternalChoice() {
        var s = SyncState()
        _ = s.handle(.native, actual: "Personal", desired: "Personal", at: t)
        XCTAssertEqual(s.handle(.schedule, actual: "Personal", desired: "School", at: t.addingTimeInterval(60)), "School")
    }
    func testNewAppTargetSupersedesPending() {
        var s = SyncState()
        XCTAssertEqual(s.handle(.app, actual: "A", desired: "B", at: t), "B")
        XCTAssertEqual(s.handle(.app, actual: "A", desired: "C", at: t.addingTimeInterval(1)), "C")
    }
    func testObserveDoesNotApplyAndOffCanRemainOff() {
        var s = SyncState()
        XCTAssertEqual(s.handle(.observe, actual: nil, desired: "A", at: t), FocusWire.noChange)
        XCTAssertEqual(s.handle(.native, actual: nil, desired: nil, at: t), FocusWire.noChange)
        XCTAssertNil(s.pending)
    }
    func testOvernightAndAllDayBoundaryPlan() {
        let c = Configuration(rules: [Rule(mode: "Sleep", start: 1320, end: 420, days: [7]), Rule(mode: "All", start: 500, end: 500, days: [2]), Rule(mode: "Disabled", start: 123, end: 456, enabled: false)])
        let plan = BridgeSchedule.boundaries(c)
        XCTAssertEqual(plan.map(\.minute), [0, 420, 1320])
        XCTAssertEqual(plan[0].days, [2,3])
        XCTAssertEqual(plan[1].days, [1])
        XCTAssertEqual(plan[2].days, [7])
    }
    func testLegacyStateDecoding() throws {
        let data = Data("{}".utf8)
        XCTAssertNil(try JSONDecoder().decode(SyncState.self, from: data).lastTrigger)
    }
}
