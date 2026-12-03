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

    public init(
        schemaVersion: Int, exportedAt: String, config: AppConfig,
        quests: [Quest], questSteps: [QuestStep], habits: [Habit],
        focusSessions: [FocusSession], distractionNotes: [DistractionNote],
        scheduleBlocks: [ScheduleBlock], rewards: [Reward], events: [EventRecord],
        focusReminders: [String]? = nil, questCategories: [QuestCategory]? = nil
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
    }
}

public enum Backup {
    public static let schemaVersion = 2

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
            questCategories: try database.allCategories()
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
        guard file.schemaVersion == 1 || file.schemaVersion == schemaVersion else {
            throw BackupError.schemaMismatch(found: file.schemaVersion)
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
            for var quest in file.quests { try quest.insert(database) }
            for var category in file.questCategories ?? [] { try category.insert(database) }
            for var step in file.questSteps { try step.insert(database) }
            for var habit in file.habits { try habit.insert(database) }
            for var session in file.focusSessions { try session.insert(database) }
            for var note in file.distractionNotes { try note.insert(database) }
            for var block in file.scheduleBlocks { try block.insert(database) }
            for var reward in file.rewards { try reward.insert(database) }
            for var event in file.events { try event.insert(database) }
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
            events: file.events.count
        )
    }
}
