import XCTest
@testable import LifeCore

/// Fixture-based tests for the compass and forecast rules. They read the
/// same cases as the web tests from `shared/testcases/` so both apps are
/// verified against the same numbers.
final class CompassRuleTests: XCTestCase {
    private var repoRoot: URL! {
        // .../<repo>/ios/Packages/LifeCore/Tests/LifeCoreTests/CompassRuleTests.swift -> repo root is 5 up
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
    }

    private func cases(named name: String) throws -> [[String: Any]] {
        let url = repoRoot.appendingPathComponent("shared/testcases/\(name)")
        let data = try Data(contentsOf: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cases = root["cases"] as? [[String: Any]] else {
            throw XCTSkip("malformed fixture \(name)")
        }
        return cases
    }

    private func events(from raw: [[String: Any]]) throws -> [EventRecord] {
        try raw.map { rawEvent in
            let data = try JSONSerialization.data(withJSONObject: rawEvent)
            return try JSONDecoder().decode(EventRecord.self, from: data)
        }
    }

    // MARK: goal forecast (shared/testcases/goalForecast.testcases.json)

    func testGoalForecastFixtures() throws {
        for rawCase in try cases(named: "goalForecast.testcases.json") {
            guard let name = rawCase["name"] as? String,
                  let today = rawCase["today"] as? String,
                  let expected = rawCase["expected"] as? [String: Any] else { continue }
            let goals = (rawCase["goals"] as? [[String: Any]] ?? []).map { rawGoal in
                GoalForecastRule.Input(
                    title: rawGoal["title"] as? String ?? "",
                    target: rawGoal["target"] as? Int ?? 0,
                    done: rawGoal["done"] as? Int ?? 0
                )
            }
            let forecast = GoalForecastRule.forecast(today: today, goals: goals)

            XCTAssertEqual(forecast.allDone, expected["allDone"] as? Bool ?? false, name)
            let expectedItems = expected["items"] as? [[String: Any]] ?? []
            XCTAssertEqual(forecast.items.count, expectedItems.count, name)
            for (item, rawItem) in zip(forecast.items, expectedItems) {
                XCTAssertEqual(item.title, rawItem["title"] as? String, name)
                XCTAssertEqual(item.target, rawItem["target"] as? Int, name)
                XCTAssertEqual(item.remaining, rawItem["remaining"] as? Int, name)
                XCTAssertEqual(item.perDay, rawItem["perDay"] as? Int, name)
                XCTAssertEqual(item.daysLeft, rawItem["daysLeft"] as? Int, name)
            }
        }
    }

    // MARK: compass stats (shared/testcases/compassStats.testcases.json)

    func testCompassStatsFixtures() throws {
        for rawCase in try cases(named: "compassStats.testcases.json") {
            guard let name = rawCase["name"] as? String,
                  let today = rawCase["today"] as? String,
                  let expected = rawCase["expected"] as? [String: Any] else { continue }
            let events = try events(from: rawCase["events"] as? [[String: Any]] ?? [])
            let sessions = (rawCase["focusSessions"] as? [[String: Any]] ?? []).map { rawSession in
                FocusSession(
                    id: rawSession["id"] as? String ?? "",
                    createdAt: "", updatedAt: "",
                    startedAt: "", endedAt: nil, kind: .mini,
                    minutes: rawSession["minutes"] as? Double ?? 0,
                    counted: rawSession["counted"] as? Bool ?? true
                )
            }
            let habits: [Habit] = (rawCase["habits"] as? [[String: Any]] ?? []).map { rawHabit in
                var habit = Habit(
                    id: rawHabit["id"] as? String ?? "",
                    createdAt: "", updatedAt: "",
                    name: "", type: .weekdays,
                    weekdays: rawHabit["weekdays"] as? [Int] ?? [],
                    targetPerWeek: rawHabit["targetPerWeek"] as? Int ?? 0
                )
                if let type = rawHabit["type"] as? String, let habitType = HabitType(rawValue: type) {
                    habit.type = habitType
                }
                return habit
            }

            let stats = CompassStatsRule.stats(
                events: events, sessions: sessions, habits: habits, today: today
            )
            if let expectedMinutes = expected["focusMinutes"] as? Double {
                XCTAssertEqual(stats.focusMinutes, expectedMinutes, accuracy: 0.001, name)
            }
            XCTAssertEqual(stats.questsCompleted, expected["questsCompleted"] as? Int ?? 0, name)
            XCTAssertEqual(stats.longestStreak, expected["longestStreak"] as? Int ?? 0, name)
            XCTAssertEqual(stats.daysSinceFirstEntry, expected["daysSinceFirstEntry"] as? Int ?? 0, name)
        }
    }

    // MARK: welcome back (shared/testcases/compassWelcome.testcases.json)

    func testCompassWelcomeFixtures() throws {
        for rawCase in try cases(named: "compassWelcome.testcases.json") {
            guard let name = rawCase["name"] as? String,
                  let today = rawCase["today"] as? String,
                  let expected = rawCase["expected"] as? [String: Any] else { continue }
            let events = try events(from: rawCase["events"] as? [[String: Any]] ?? [])
            let state = CompassWelcomeRule.welcomeBack(events: events, today: today)
            XCTAssertEqual(state.showWelcome, expected["showWelcome"] as? Bool ?? false, name)
            XCTAssertEqual(state.daysSinceLastEvent, expected["daysSinceLastEvent"] as? Int ?? 0, name)
        }
    }
}
