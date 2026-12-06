import XCTest
@testable import LifeCore

final class CompassDbTests: XCTestCase {
    private var path: String!

    override func setUpWithError() throws {
        path = FileManager.default.temporaryDirectory
            .appendingPathComponent("compasstest-\(UUID().uuidString).sqlite").path
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(atPath: path)
    }

    private func makeDatabase() throws -> LifeDatabase {
        try LifeDatabase(path: path)
    }

    func testWeeklyGoalCrudAndQueries() throws {
        let db = try makeDatabase()
        let goal = WeeklyGoal(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            title: "Fokusrunden", counter: .focusRounds, target: 6, position: 0
        )
        _ = try db.write { try Repo.create(goal, in: $0) }

        let loaded = try db.allWeeklyGoals()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].title, "Fokusrunden")
        XCTAssertEqual(loaded[0].counter, .focusRounds)

        _ = try db.write { try Repo.softDelete(loaded[0], in: $0) }
        XCTAssertEqual(try db.allWeeklyGoals().count, 0)
    }

    func testCompassEntryFieldUpdate() throws {
        let db = try makeDatabase()
        let entry = CompassEntry(id: Identities.newId(), createdAt: "", updatedAt: "")
        _ = try db.write { try Repo.create(entry, in: $0) }

        var updated = try db.allCompassEntries()[0]
        updated.whyStudy = "Weil es Spaß macht."
        _ = try db.write { try Repo.update(updated, in: $0) }

        let reloaded = try db.allCompassEntries()
        XCTAssertEqual(reloaded.count, 1)
        XCTAssertEqual(reloaded[0].whyStudy, "Weil es Spaß macht.")
        XCTAssertEqual(reloaded[0].wantToReach, "")
        XCTAssertGreaterThan(reloaded[0].updatedAt, reloaded[0].createdAt)
    }

    func testCompassEntryQuestionFieldsRoundTrip() throws {
        let db = try makeDatabase()
        let entry = CompassEntry(id: Identities.newId(), createdAt: "", updatedAt: "")
        _ = try db.write { try Repo.create(entry, in: $0) }

        // Defaults: empty questions.
        var loaded = try db.allCompassEntries()[0]
        XCTAssertEqual(loaded.whyStudyQuestion, "")

        loaded.whyStudyQuestion = "Warum lerne ich Japanisch?"
        loaded.whyStudy = "Weil ich nach Tokyo will."
        _ = try db.write { try Repo.update(loaded, in: $0) }

        let reloaded = try db.allCompassEntries()
        XCTAssertEqual(reloaded[0].whyStudyQuestion, "Warum lerne ich Japanisch?")
        XCTAssertEqual(reloaded[0].wantToReachQuestion, "")
        XCTAssertEqual(reloaded[0].whyStudy, "Weil ich nach Tokyo will.")
    }

    /// Older exports (schema v3) have no question fields; decoding must
    /// fall back to empty strings instead of failing.
    func testCompassEntryDecodesLegacyBackupWithoutQuestionFields() throws {
        let json = """
        {
          "id": "entry-1", "createdAt": "2026-12-01T10:00:00.000Z",
          "updatedAt": "2026-12-01T10:00:00.000Z", "deletedAt": null,
          "whyStudy": "Weil ich Dinge bauen will.", "wantToReach": "", "whatExcited": ""
        }
        """
        let entry = try JSONDecoder().decode(CompassEntry.self, from: Data(json.utf8))
        XCTAssertEqual(entry.whyStudy, "Weil ich Dinge bauen will.")
        XCTAssertEqual(entry.whyStudyQuestion, "")
        XCTAssertEqual(entry.wantToReachQuestion, "")
        XCTAssertEqual(entry.whatExcitedQuestion, "")

        let encoded = try JSONEncoder().encode(entry)
        let roundTripped = try JSONDecoder().decode(CompassEntry.self, from: encoded)
        XCTAssertEqual(roundTripped, entry)
    }

    func testMilestoneAndFunTaskQueries() throws {
        let db = try makeDatabase()
        let milestone = Milestone(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            title: "Prüfung 1", date: "2026-02-15", kind: .exam, doneAt: nil
        )
        let task = FunTask(id: Identities.newId(), createdAt: "", updatedAt: "", title: "Spaziergang")
        _ = try db.write { database in
            try Repo.create(milestone, in: database)
            try Repo.create(task, in: database)
        }

        let milestones = try db.allMilestones()
        XCTAssertEqual(milestones.count, 1)
        XCTAssertEqual(milestones[0].kind, .exam)
        XCTAssertNil(milestones[0].doneAt)

        let funTasks = try db.allFunTasks()
        XCTAssertEqual(funTasks.count, 1)
        XCTAssertEqual(funTasks[0].title, "Spaziergang")
    }
}
