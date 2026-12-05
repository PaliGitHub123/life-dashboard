import XCTest
@testable import LifeCore

/// Fixture-based tests. They read the same cases as the web tests from
/// `shared/testcases/` so both apps are verified against the same numbers.
final class FixtureTests: XCTestCase {
    private var repoRoot: URL! {
        // .../<repo>/ios/Packages/LifeCore/Tests/LifeCoreTests/FixtureTests.swift -> repo root is 5 up
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
    }

    private var config: AppConfig!

    override func setUpWithError() throws {
        config = try AppConfig.load(from: repoRoot.appendingPathComponent("shared/config/defaults.json"))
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

    private func events(from raw: [[String: Any]]) throws -> [AppEvent] {
        try raw.map { rawEvent in
            let data = try JSONSerialization.data(withJSONObject: rawEvent)
            return try JSONDecoder().decode(AppEvent.self, from: data)
        }
    }

    private func eventRecords(from raw: [[String: Any]]) throws -> [EventRecord] {
        try raw.map { rawEvent in
            let data = try JSONSerialization.data(withJSONObject: rawEvent)
            return try JSONDecoder().decode(EventRecord.self, from: data)
        }
    }

    func testXpFixtures() throws {
        for rawCase in try cases(named: "xp.testcases.json") {
            guard let name = rawCase["name"] as? String else { continue }
            let events = try events(from: rawCase["events"] as? [[String: Any]] ?? [])

            if let expectedXp = rawCase["expectedXp"] as? Int {
                XCTAssertEqual(XP.total(events, config: config), expectedXp, name)
            }
            if let totalXp = rawCase["totalXp"] as? Int,
               let expectedCoins = rawCase["expectedCoins"] as? Int {
                XCTAssertEqual(XP.coinsFromXp(totalXp, config: config), expectedCoins, name)
            }
            if let expectedBalance = rawCase["expectedCoinBalance"] as? Int {
                XCTAssertEqual(XP.coinBalance(events, config: config), expectedBalance, name)
            }
        }
    }

    func testLevelFixtures() throws {
        for rawCase in try cases(named: "level.testcases.json") {
            guard let name = rawCase["name"] as? String,
                  let xp = rawCase["xp"] as? Int,
                  let expectedLevel = rawCase["expectedLevel"] as? Int else { continue }

            let info = Level.info(xp: xp, config: config)
            XCTAssertEqual(info.level, expectedLevel, name)
            if let expectedInto = rawCase["expectedXpIntoLevel"] as? Int {
                XCTAssertEqual(info.xpIntoLevel, expectedInto, name)
            }
            if let expectedForNext = rawCase["expectedXpForNextLevel"] as? Int {
                XCTAssertEqual(info.xpForNextLevel, expectedForNext, name)
            }
        }
    }

    func testScheduleProgressFixtures() throws {
        for rawCase in try cases(named: "scheduleProgress.testcases.json") {
            guard let name = rawCase["name"] as? String,
                  let from = rawCase["from"] as? String,
                  let to = rawCase["to"] as? String,
                  let category = rawCase["category"] as? String,
                  let expected = rawCase["expected"] as? Int else { continue }
            let events = try eventRecords(from: rawCase["events"] as? [[String: Any]] ?? [])
            XCTAssertEqual(
                ScheduleProgress.count(events: events, category: category, from: from, to: to),
                expected,
                name
            )
        }
    }
}
