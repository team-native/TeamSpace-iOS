import XCTest
@testable import TeamSpace

/// Native 연혁 — 웹 lib/history.ts 와 같은 내용, 월별로 묶어 최신이 위
final class NativeHistoryTests: XCTestCase {
    func testGroupsByMonthNewestFirst() {
        let months = NativeHistory.months()
        XCTAssertEqual(months.map(\.month), ["2026.08", "2026.07", "2026.06", "2026.05", "2026.04", "2026.03"])
        XCTAssertEqual(months[1].events.count, 6)
        XCTAssertEqual(months.flatMap(\.events).count, NativeHistory.events.count)
        XCTAssertEqual(months.last?.events.first?.date, "2026.03.03–06")
    }
}
