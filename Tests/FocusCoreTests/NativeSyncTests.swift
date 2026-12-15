import Foundation
import XCTest
@testable import FocusCore
final class NativeSyncTests: XCTestCase {
    let t = Date(timeIntervalSince1970: 1000)
    func testUnknownVersusOff() {
        var s = SyncState()
        XCTAssertNil(s.observation)
        s.report(nil, at: t)
        XCTAssertNotNil(s.observation)
        XCTAssertNil(s.observation?.mode)
        XCTAssertEqual(try FocusWire.decode("__OFF__"), nil)
        XCTAssertThrowsError(try FocusWire.decode("__NO_CHANGE__"))
        XCTAssertThrowsError(try FocusWire.decode(""))
    }
    func testNoChangeAndConfirmation() {
        var s = SyncState()
        XCTAssertEqual(s.reconcile(actual: "A", desired: "A", at: t), FocusWire.noChange)
        XCTAssertEqual(s.reconcile(actual: "A", desired: "B", at: t), "B")
        XCTAssertNotNil(s.pending)
        s.report("A", at: t.addingTimeInterval(1))
        XCTAssertNotNil(s.pending)
        s.report("B", at: t.addingTimeInterval(2))
        XCTAssertNil(s.pending)
        XCTAssertEqual(s.lastConfirmedAt, t.addingTimeInterval(2))
    }
    func testDuplicateAndRetry() {
        var s = SyncState()
        XCTAssertEqual(s.reconcile(actual: "A", desired: nil, at: t), FocusWire.off)
        XCTAssertEqual(s.reconcile(actual: "A", desired: nil, at: t.addingTimeInterval(5)), FocusWire.noChange)
        XCTAssertEqual(s.reconcile(actual: "A", desired: nil, at: t.addingTimeInterval(31)), FocusWire.off)
    }
    func testStaleAndOutOfOrder() {
        var s = SyncState()
        s.report("B", at: t)
        s.report("A", at: t.addingTimeInterval(-1))
        XCTAssertEqual(s.observation?.mode, "B")
        XCTAssertEqual(s.observation?.isStale(at: t.addingTimeInterval(301)), true)
    }
    func testReportOnlyNeverRequestsChange() {
        var s = SyncState()
        s.report("Manual", at: t)
        XCTAssertNil(s.pending)
        XCTAssertEqual(s.observation?.mode, "Manual")
    }
}
