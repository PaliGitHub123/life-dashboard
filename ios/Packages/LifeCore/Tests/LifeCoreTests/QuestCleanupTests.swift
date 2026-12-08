import XCTest
@testable import LifeCore

/// Same cases as `web/src/rules/questCleanup.test.ts`. Local time, like JS
/// `new Date(iso)` without timezone suffix.
final class QuestCleanupTests: XCTestCase {
    private func localDate(_ iso: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter.date(from: iso)!
    }

    func testBoundaryIsFourAmTodayAfterFourAm() {
        XCTAssertEqual(
            lastFourAmBoundary(now: localDate("2026-01-15T10:00:00")),
            localDate("2026-01-15T04:00:00")
        )
    }

    func testBoundaryIsFourAmYesterdayBeforeFourAm() {
        XCTAssertEqual(
            lastFourAmBoundary(now: localDate("2026-01-15T02:00:00")),
            localDate("2026-01-14T04:00:00")
        )
    }

    func testBoundaryIsExactlyFourAmAtFourAm() {
        XCTAssertEqual(
            lastFourAmBoundary(now: localDate("2026-01-15T04:00:00")),
            localDate("2026-01-15T04:00:00")
        )
    }

    func testExpiresQuestCompletedYesterdayEvening() {
        XCTAssertTrue(isCompletedQuestExpired(completedAt: "2026-01-14T21:30:00", now: localDate("2026-01-15T10:00:00")))
    }

    func testExpiresQuestCompletedDaysAgo() {
        XCTAssertTrue(isCompletedQuestExpired(completedAt: "2026-01-10T08:00:00", now: localDate("2026-01-15T10:00:00")))
    }

    func testKeepsQuestCompletedTodayAfterFourAm() {
        XCTAssertFalse(isCompletedQuestExpired(completedAt: "2026-01-15T05:00:00", now: localDate("2026-01-15T10:00:00")))
    }

    func testKeepsQuestCompletedShortlyBeforeFourAmWhileStillNight() {
        XCTAssertFalse(isCompletedQuestExpired(completedAt: "2026-01-15T02:00:00", now: localDate("2026-01-15T03:00:00")))
    }

    func testExpiresQuestCompletedShortlyBeforeFourAmOnceNextMorningCame() {
        XCTAssertTrue(isCompletedQuestExpired(completedAt: "2026-01-15T03:59:00", now: localDate("2026-01-16T09:00:00")))
    }
}
