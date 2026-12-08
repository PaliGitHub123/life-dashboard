import Foundation
import GRDB

/// Local SQLite database via GRDB. Schema mirrors the Dexie tables of the web
/// app; deletion is always a soft delete via `deletedAt`.
public final class LifeDatabase: Sendable {
    public let dbQueue: DatabaseQueue

    public init(path: String) throws {
        var configuration = Configuration()
        configuration.foreignKeysEnabled = true
        dbQueue = try DatabaseQueue(path: path, configuration: configuration)
        try migrate()
    }

    public static func defaultPath(appSupport: FileManager = .default) -> String {
        let directory = appSupport.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LifeDashboard", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("life-dashboard.sqlite").path
    }

    private func migrate() throws {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1") { database in
            try database.create(table: "quests") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("title", .text).notNull()
                table.column("notes", .text)
                table.column("size", .text).notNull()
                table.column("categoryId", .text)
                table.column("dueDate", .text)
                table.column("completedAt", .text)
            }
            try database.create(table: "questCategories") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("name", .text).notNull()
            }
            try database.create(table: "questSteps") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("questId", .text).notNull().references("quests")
                table.column("title", .text).notNull()
                table.column("done", .boolean).notNull()
                table.column("position", .integer).notNull()
            }
            try database.create(table: "habits") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("name", .text).notNull()
                table.column("type", .text).notNull()
                table.column("weekdays", .text).notNull()
                table.column("targetPerWeek", .integer).notNull()
            }
            try database.create(table: "focusSessions") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("startedAt", .text).notNull()
                table.column("endedAt", .text)
                table.column("kind", .text).notNull()
                table.column("minutes", .double).notNull()
                table.column("counted", .boolean).notNull()
            }
            try database.create(table: "distractionNotes") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("sessionId", .text)
                table.column("text", .text).notNull()
                table.column("resolved", .boolean).notNull()
            }
            try database.create(table: "scheduleBlocks") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("date", .text).notNull()
                table.column("start", .text).notNull()
                table.column("end", .text).notNull()
                table.column("category", .text).notNull()
                table.column("title", .text)
                table.column("tentative", .boolean).notNull()
                table.column("done", .boolean).notNull()
                table.column("repeat", .text).notNull()
                table.column("repeatOf", .text)
                table.column("color", .text)
            }
            try database.create(table: "rewards") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("name", .text).notNull()
                table.column("cost", .integer).notNull()
                table.column("redeemedAt", .text)
            }
            try database.create(table: "events") { table in
                table.column("id", .text).primaryKey()
                table.column("at", .text).notNull()
                table.column("type", .text).notNull()
                table.column("sessionId", .text)
                table.column("questId", .text)
                table.column("habitId", .text)
                table.column("blockId", .text)
                table.column("category", .text)
                table.column("kind", .text)
                table.column("size", .text)
                table.column("cost", .integer)
            }
        }

        migrator.registerMigration("v2") { database in
            try database.create(table: "weeklyGoals") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("title", .text).notNull()
                table.column("counter", .text).notNull()
                table.column("target", .integer).notNull()
                table.column("position", .integer).notNull()
            }
            try database.create(table: "compassEntries") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("whyStudy", .text).notNull()
                table.column("wantToReach", .text).notNull()
                table.column("whatExcited", .text).notNull()
            }
            try database.create(table: "milestones") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("title", .text).notNull()
                table.column("date", .text).notNull()
                table.column("kind", .text).notNull()
                table.column("doneAt", .text)
            }
            try database.create(table: "funTasks") { table in
                table.column("id", .text).primaryKey()
                table.column("createdAt", .text).notNull()
                table.column("updatedAt", .text).notNull()
                table.column("deletedAt", .text)
                table.column("title", .text).notNull()
            }
        }

        migrator.registerMigration("v3") { database in
            // Editable compass questions (schema v4); empty means default.
            try database.alter(table: "compassEntries") { table in
                table.add(column: "whyStudyQuestion", .text).notNull().defaults(to: "")
                table.add(column: "wantToReachQuestion", .text).notNull().defaults(to: "")
                table.add(column: "whatExcitedQuestion", .text).notNull().defaults(to: "")
            }
        }

        migrator.registerMigration("v4") { database in
            // Quest category display order (schema v5); creation order applies.
            try database.alter(table: "questCategories") { table in
                table.add(column: "position", .integer).notNull().defaults(to: 0)
            }
            let categories = try QuestCategory.order(Column("createdAt"), Column("id")).fetchAll(database)
            for (index, var category) in categories.enumerated() {
                category.position = index
                try category.update(database)
            }
        }

        migrator.registerMigration("v5") { database in
            // "Kleiner machen": quest_split events carry the number of new steps.
            try database.alter(table: "events") { table in
                table.add(column: "steps", .integer)
            }
        }

        migrator.registerMigration("v6") { database in
            // Checkable weekly goals (ticked by hand) and calendar blocks
            // linked to a weekly goal; nil means false/unlinked.
            try database.alter(table: "weeklyGoals") { table in
                table.add(column: "checkable", .boolean)
            }
            try database.alter(table: "scheduleBlocks") { table in
                table.add(column: "goalId", .text)
            }
        }

        try migrator.migrate(dbQueue)
    }
}

/// Central creation of timestamps and UUIDs (hybrid logical clocks later).
public enum Identities {
    public static func newId() -> String {
        UUID().uuidString.lowercased()
    }
}

/// Repository functions: create (with timestamps), update (bumps updatedAt),
/// soft delete, append-only event log.
public enum Repo {
    public static func create<T: SoftDeletable>(_ entity: T, in database: Database) throws -> T {
        let now = Dates.nowIso()
        var mutable = entity
        mutable.createdAt = now
        mutable.updatedAt = now
        mutable.deletedAt = nil
        try mutable.insert(database)
        return mutable
    }

    public static func update<T: SoftDeletable>(_ entity: T, in database: Database) throws {
        var mutable = entity
        mutable.updatedAt = Dates.nowIso()
        try mutable.update(database)
    }

    public static func softDelete<T: SoftDeletable>(_ entity: T, in database: Database) throws {
        var mutable = entity
        mutable.deletedAt = Dates.nowIso()
        mutable.updatedAt = mutable.deletedAt!
        try mutable.update(database)
    }

    /// Appends an event. An id can never be written twice (append-only log).
    public static func appendEvent(_ event: EventRecord, in database: Database) throws {
        let existing = try EventRecord.fetchOne(database, key: event.id)
        if existing != nil {
            throw RepoError.eventAlreadyExists(event.id)
        }
        var insertable = event
        try insertable.insert(database)
    }

    public enum RepoError: Error {
        case eventAlreadyExists(String)
    }
}

// MARK: - Queries

public extension LifeDatabase {
    func allQuests() throws -> [Quest] {
        try dbQueue.read { try Quest.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    func allCategories() throws -> [QuestCategory] {
        try dbQueue.read {
            try QuestCategory.filter(Column("deletedAt") == nil)
                .order(Column("position"), Column("createdAt")).fetchAll($0)
        }
    }

    func allSteps() throws -> [QuestStep] {
        try dbQueue.read { try QuestStep.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    /// Open steps of one quest, ordered by position (used when deleting a quest).
    func openSteps(questId: String) throws -> [QuestStep] {
        try dbQueue.read {
            try QuestStep
                .filter(Column("questId") == questId && Column("deletedAt") == nil)
                .order(Column("position"))
                .fetchAll($0)
        }
    }

    func allHabits() throws -> [Habit] {
        try dbQueue.read { try Habit.filter(Column("deletedAt") == nil).order(Column("createdAt")).fetchAll($0) }
    }

    func allSessions() throws -> [FocusSession] {
        try dbQueue.read { try FocusSession.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    func openSession() throws -> FocusSession? {
        try dbQueue.read { try FocusSession.filter(Column("endedAt") == nil && Column("deletedAt") == nil).fetchOne($0) }
    }

    func allNotes() throws -> [DistractionNote] {
        try dbQueue.read { try DistractionNote.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    func allBlocks() throws -> [ScheduleBlock] {
        try dbQueue.read { try ScheduleBlock.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    func allRewards() throws -> [Reward] {
        try dbQueue.read { try Reward.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    func allWeeklyGoals() throws -> [WeeklyGoal] {
        try dbQueue.read {
            try WeeklyGoal.filter(Column("deletedAt") == nil)
                .order(Column("position"), Column("createdAt")).fetchAll($0)
        }
    }

    /// Whether the weekly-goals table holds any row at all, deleted ones
    /// included (the seeding check in the web app looks at the raw table).
    func anyWeeklyGoalExists() throws -> Bool {
        try dbQueue.read { try WeeklyGoal.fetchOne($0) != nil }
    }

    func allCompassEntries() throws -> [CompassEntry] {
        try dbQueue.read { try CompassEntry.filter(Column("deletedAt") == nil).fetchAll($0) }
    }

    func allMilestones() throws -> [Milestone] {
        try dbQueue.read {
            try Milestone.filter(Column("deletedAt") == nil)
                .order(Column("date"), Column("createdAt")).fetchAll($0)
        }
    }

    func allFunTasks() throws -> [FunTask] {
        try dbQueue.read {
            try FunTask.filter(Column("deletedAt") == nil).order(Column("createdAt")).fetchAll($0)
        }
    }

    func allEvents() throws -> [EventRecord] {
        try dbQueue.read { try EventRecord.order(Column("at")).fetchAll($0) }
    }

    /// Whether an append-only event of the given type already exists for a key
    /// (e.g. questId/blockId) — used to avoid duplicate XP events.
    func eventExists(type: String, field: String, value: String) throws -> Bool {
        try dbQueue.read { database in
            try EventRecord
                .filter(Column("type") == type && Column(field) == value)
                .fetchOne(database) != nil
        }
    }

    func write<T>(_ body: (Database) throws -> T) throws -> T {
        try dbQueue.write(body)
    }
}
