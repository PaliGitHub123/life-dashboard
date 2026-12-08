import Foundation

/// Versioned backup format, matching `shared/types.ts` ExportFile exactly.
public struct ExportFile: Codable, Sendable {
    public var schemaVersion: Int
    public var exportedAt: String
    public var config: AppConfig
    public var quests: [Quest]
    public var questSteps: [QuestStep]
    public var habits: [Habit]
    public var focusSessions: [FocusSession]
    public var distractionNotes: [DistractionNote]
    public var scheduleBlocks: [ScheduleBlock]
    public var rewards: [Reward]
    public var events: [EventRecord]
    public var focusReminders: [String]?
    public var questCategories: [QuestCategory]?
    /// Optional for schema v1/v2 backups created before the compass existed.
    public var compassEntries: [CompassEntry]?
    public var milestones: [Milestone]?
    public var funTasks: [FunTask]?
    /// Optional for backups created before weekly goals became editable.
    public var weeklyGoals: [WeeklyGoal]?

    public init(
        schemaVersion: Int, exportedAt: String, config: AppConfig,
        quests: [Quest], questSteps: [QuestStep], habits: [Habit],
        focusSessions: [FocusSession], distractionNotes: [DistractionNote],
        scheduleBlocks: [ScheduleBlock], rewards: [Reward], events: [EventRecord],
        focusReminders: [String]? = nil, questCategories: [QuestCategory]? = nil,
        compassEntries: [CompassEntry]? = nil, milestones: [Milestone]? = nil,
        funTasks: [FunTask]? = nil, weeklyGoals: [WeeklyGoal]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.config = config
        self.quests = quests
        self.questSteps = questSteps
        self.habits = habits
        self.focusSessions = focusSessions
        self.distractionNotes = distractionNotes
        self.scheduleBlocks = scheduleBlocks
        self.rewards = rewards
        self.events = events
        self.focusReminders = focusReminders
        self.questCategories = questCategories
        self.compassEntries = compassEntries
        self.milestones = milestones
        self.funTasks = funTasks
        self.weeklyGoals = weeklyGoals
    }
}

public enum Backup {
    public static let schemaVersion = 5

    public struct ImportResult: Equatable, Sendable {
        public var quests: Int
        public var questCategories: Int
        public var questSteps: Int
        public var habits: Int
        public var focusSessions: Int
        public var distractionNotes: Int
        public var scheduleBlocks: Int
        public var rewards: Int
        public var events: Int
        public var compassEntries: Int
        public var milestones: Int
        public var funTasks: Int
        public var weeklyGoals: Int
    }

    public enum BackupError: Error, Equatable {
        case schemaMismatch(found: Int)
    }

    /// Reads the whole database into the versioned export format.
    public static func exportData(_ database: LifeDatabase, config: AppConfig, focusReminders: [String]) throws -> ExportFile {
        ExportFile(
            schemaVersion: schemaVersion,
            exportedAt: Dates.nowIso(),
            config: config,
            quests: try database.allQuests(),
            questSteps: try database.allSteps(),
            habits: try database.allHabits(),
            focusSessions: try database.allSessions(),
            distractionNotes: try database.allNotes(),
            scheduleBlocks: try database.allBlocks(),
            rewards: try database.allRewards(),
            events: try database.allEvents(),
            focusReminders: focusReminders,
            // Display order goes into the file (web: `backup.ts` sorts likewise).
            questCategories: try database.allCategories(),
            compassEntries: try database.allCompassEntries(),
            milestones: try database.allMilestones(),
            funTasks: try database.allFunTasks(),
            weeklyGoals: try database.allWeeklyGoals()
        )
    }

    public static func encode(_ file: ExportFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    public static func decode(_ data: Data) throws -> ExportFile {
        try JSONDecoder().decode(ExportFile.self, from: data)
    }

    /// Replaces the whole database with an imported backup.
    public static func importData(
        _ file: ExportFile,
        into database: LifeDatabase,
        focusReminders: (String) -> Void
    ) throws -> ImportResult {
        // v3 predates the editable compass questions, v5 the category order.
        guard file.schemaVersion == 1 || file.schemaVersion == 2 || file.schemaVersion == 3
            || file.schemaVersion == 4 || file.schemaVersion == schemaVersion else {
            throw BackupError.schemaMismatch(found: file.schemaVersion)
        }
        // v1-v4 backups have no display order; creation order applies.
        let importedCategories = (file.questCategories ?? []).enumerated().map { index, category in
            var updated = category
            if file.schemaVersion < 5 { updated.position = index }
            return updated
        }
        try database.dbQueue.write { database in
            try database.execute(sql: "DELETE FROM quests")
            try database.execute(sql: "DELETE FROM questCategories")
            try database.execute(sql: "DELETE FROM questSteps")
            try database.execute(sql: "DELETE FROM habits")
            try database.execute(sql: "DELETE FROM focusSessions")
            try database.execute(sql: "DELETE FROM distractionNotes")
            try database.execute(sql: "DELETE FROM scheduleBlocks")
            try database.execute(sql: "DELETE FROM rewards")
            try database.execute(sql: "DELETE FROM events")
            try database.execute(sql: "DELETE FROM weeklyGoals")
            try database.execute(sql: "DELETE FROM compassEntries")
            try database.execute(sql: "DELETE FROM milestones")
            try database.execute(sql: "DELETE FROM funTasks")
            for var quest in file.quests { try quest.insert(database) }
            for var category in importedCategories { try category.insert(database) }
            for var step in file.questSteps { try step.insert(database) }
            for var habit in file.habits { try habit.insert(database) }
            for var session in file.focusSessions { try session.insert(database) }
            for var note in file.distractionNotes { try note.insert(database) }
            for var block in file.scheduleBlocks { try block.insert(database) }
            for var reward in file.rewards { try reward.insert(database) }
            for var event in file.events { try event.insert(database) }
            // Older backups have no checkable flag; goals counted from events.
            let importedGoals = (file.weeklyGoals ?? []).map { goal -> WeeklyGoal in
                var updated = goal
                if updated.checkable == nil { updated.checkable = false }
                return updated
            }
            for var goal in importedGoals { try goal.insert(database) }
            for var entry in file.compassEntries ?? [] { try entry.insert(database) }
            for var milestone in file.milestones ?? [] { try milestone.insert(database) }
            for var task in file.funTasks ?? [] { try task.insert(database) }
        }
        if let reminders = file.focusReminders {
            focusReminders(reminders.joined(separator: "\n"))
        }
        return ImportResult(
            quests: file.quests.count,
            questCategories: file.questCategories?.count ?? 0,
            questSteps: file.questSteps.count,
            habits: file.habits.count,
            focusSessions: file.focusSessions.count,
            distractionNotes: file.distractionNotes.count,
            scheduleBlocks: file.scheduleBlocks.count,
            rewards: file.rewards.count,
            events: file.events.count,
            compassEntries: file.compassEntries?.count ?? 0,
            milestones: file.milestones?.count ?? 0,
            funTasks: file.funTasks?.count ?? 0,
            weeklyGoals: file.weeklyGoals?.count ?? 0
        )
    }
}
