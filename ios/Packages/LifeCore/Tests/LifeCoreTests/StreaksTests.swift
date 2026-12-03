import XCTest
@testable import LifeCore

/// Fixture-based tests: same cases as the web tests (`shared/testcases/`).
/// Cases with a habit verify `habitStreak`; cases with `"habit": null`
/// verify `dayStreak` with the category predicates.
final class StreaksTests: XCTestCase {
    private var repoRoot: URL! {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
    }

    private static func predicate(name: String) -> (EventRecord) -> Bool {
        if name.contains("learning") { return Streaks.isFocusActivity }
        if name.contains("couple") { return Streaks.isCoupleActivity }
        return Streaks.isRecoveryActivity
    }

    func testStreakFixtures() throws {
        let url = repoRoot.appendingPathComponent("shared/testcases/streaks.testcases.json")
        let data = try Data(contentsOf: url)
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let cases = root["cases"] as? [[String: Any]] ?? []

        XCTAssertTrue(cases.count > 0, "fixtures must exist")

        for rawCase in cases {
            let name = rawCase["name"] as? String ?? "unnamed"
            let today = rawCase["today"] as? String ?? ""
            var events: [EventRecord] = []
            for rawEvent in rawCase["events"] as? [[String: Any]] ?? [] {
                let jsonData = try JSONSerialization.data(withJSONObject: rawEvent)
                events.append(try JSONDecoder().decode(EventRecord.self, from: jsonData))
            }
            let expected = rawCase["expected"] as? Int

            if let rawHabit = rawCase["habit"] as? [String: Any] {
                let habit = Habit(
                    id: rawHabit["id"] as? String ?? "h",
                    createdAt: "", updatedAt: "",
                    name: "test",
                    type: HabitType(rawValue: rawHabit["type"] as? String ?? "weekdays") ?? .weekdays,
                    weekdays: rawHabit["weekdays"] as? [Int] ?? [],
                    targetPerWeek: rawHabit["targetPerWeek"] as? Int ?? 0
                )
                let streak = Streaks.habitStreak(
                    Streaks.HabitStreakInput(habit: habit, events: events, today: today)
                )
                XCTAssertEqual(streak, expected, name)
            } else {
                let streak = Streaks.dayStreak(
                    events: events,
                    match: Self.predicate(name: name),
                    today: today
                )
                XCTAssertEqual(streak, expected, name)
            }
        }
    }
}
