import Foundation
import GRDB

// Domain model, ported from `shared/types.ts` (schema v3).
// JSON field names match the web export format exactly.

public enum QuestSize: String, Codable, Sendable {
    case small, medium, large
}

public enum HabitType: String, Codable, Sendable {
    case weekdays, weeklyTarget
}

public enum FocusKind: String, Codable, Sendable {
    case mini, round15, round25
}

public enum ScheduleCategory: String, Codable, Sendable, CaseIterable {
    case uni, job, study, recovery, couple
}

public enum ScheduleRepeat: String, Codable, Sendable {
    case none, weekly, biweekly
}

public protocol SoftDeletable: Codable, FetchableRecord, MutablePersistableRecord, Identifiable, Sendable {
    var id: String { get set }
    var createdAt: String { get set }
    var updatedAt: String { get set }
    var deletedAt: String? { get set }
}

public extension SoftDeletable {
    var isDeleted: Bool { deletedAt != nil }
}

public struct Quest: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var title: String
    public var notes: String?
    public var size: QuestSize
    public var categoryId: String?
    /// YYYY-MM-DD or null
    public var dueDate: String?
    public var completedAt: String?

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                title: String, notes: String? = nil, size: QuestSize, categoryId: String? = nil,
                dueDate: String? = nil, completedAt: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.title = title
        self.notes = notes
        self.size = size
        self.categoryId = categoryId
        self.dueDate = dueDate
        self.completedAt = completedAt
    }
}

public struct QuestCategory: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var name: String
    /// Stable display order (schema v5); older backups without it decode as 0.
    public var position: Int

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil, name: String, position: Int = 0) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.name = name
        self.position = position
    }
}

public struct QuestStep: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var questId: String
    public var title: String
    public var done: Bool
    public var position: Int

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                questId: String, title: String, done: Bool, position: Int) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.questId = questId
        self.title = title
        self.done = done
        self.position = position
    }
}

public struct Habit: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var name: String
    public var type: HabitType
    /// 0 = Sunday .. 6 = Saturday
    public var weekdays: [Int]
    public var targetPerWeek: Int

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                name: String, type: HabitType, weekdays: [Int], targetPerWeek: Int) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.name = name
        self.type = type
        self.weekdays = weekdays
        self.targetPerWeek = targetPerWeek
    }

    // Database column: weekdays as JSON string.
    public static func weekdaysToJson(_ weekdays: [Int]) -> String {
        (try? String(data: JSONEncoder().encode(weekdays), encoding: .utf8)) ?? "[]"
    }

    public static func weekdaysFromJson(_ json: String) -> [Int] {
        (try? JSONDecoder().decode([Int].self, from: Data(json.utf8))) ?? []
    }

    // MARK: GRDB persistence

    public init(row: Row) throws {
        id = row["id"] as String? ?? ""
        createdAt = row["createdAt"] as String? ?? ""
        updatedAt = row["updatedAt"] as String? ?? ""
        deletedAt = row["deletedAt"] as String?
        name = row["name"] as String? ?? ""
        type = HabitType(rawValue: row["type"] as String? ?? "") ?? .weekdays
        weekdays = Habit.weekdaysFromJson(row["weekdays"] as String? ?? "[]")
        targetPerWeek = row["targetPerWeek"] as Int? ?? 0
    }

    public func encode(to container: inout PersistenceContainer) {
        container["id"] = id
        container["createdAt"] = createdAt
        container["updatedAt"] = updatedAt
        container["deletedAt"] = deletedAt
        container["name"] = name
        container["type"] = type.rawValue
        container["weekdays"] = Habit.weekdaysToJson(weekdays)
        container["targetPerWeek"] = targetPerWeek
    }

    // MARK: JSON (export format, field names from shared/types.ts)

    private enum JSONKeys: String, CodingKey {
        case id, createdAt, updatedAt, deletedAt, name, type, weekdays, targetPerWeek
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: JSONKeys.self)
        id = try container.decode(String.self, forKey: .id)
        createdAt = try container.decode(String.self, forKey: .createdAt)
        updatedAt = try container.decode(String.self, forKey: .updatedAt)
        deletedAt = try container.decodeIfPresent(String.self, forKey: .deletedAt)
        name = try container.decode(String.self, forKey: .name)
        type = try container.decode(HabitType.self, forKey: .type)
        weekdays = try container.decode([Int].self, forKey: .weekdays)
        targetPerWeek = try container.decode(Int.self, forKey: .targetPerWeek)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: JSONKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(deletedAt, forKey: .deletedAt)
        try container.encode(name, forKey: .name)
        try container.encode(type, forKey: .type)
        try container.encode(weekdays, forKey: .weekdays)
        try container.encode(targetPerWeek, forKey: .targetPerWeek)
    }
}

public struct FocusSession: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var startedAt: String
    public var endedAt: String?
    public var kind: FocusKind
    public var minutes: Double
    /// false while the session is below the 5-minute mini threshold
    public var counted: Bool

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                startedAt: String, endedAt: String? = nil, kind: FocusKind = .mini,
                minutes: Double = 0, counted: Bool = false) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.kind = kind
        self.minutes = minutes
        self.counted = counted
    }
}

public struct DistractionNote: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var sessionId: String?
    public var text: String
    public var resolved: Bool

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                sessionId: String? = nil, text: String, resolved: Bool = false) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.sessionId = sessionId
        self.text = text
        self.resolved = resolved
    }
}

public struct ScheduleBlock: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    /// YYYY-MM-DD
    public var date: String
    /// HH:MM
    public var start: String
    /// HH:MM
    public var end: String
    public var category: ScheduleCategory
    public var title: String?
    public var tentative: Bool
    public var done: Bool
    public var `repeat`: ScheduleRepeat
    public var repeatOf: String?
    /// custom color as hex (#rrggbb), null = category color
    public var color: String?
    /// weekly goal this block counts towards when done, nil = unlinked
    public var goalId: String?

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                date: String, start: String, end: String, category: ScheduleCategory,
                title: String? = nil, tentative: Bool = false, done: Bool = false,
                `repeat`: ScheduleRepeat = .none, repeatOf: String? = nil, color: String? = nil,
                goalId: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.date = date
        self.start = start
        self.end = end
        self.category = category
        self.title = title
        self.tentative = tentative
        self.done = done
        self.`repeat` = `repeat`
        self.repeatOf = repeatOf
        self.color = color
        self.goalId = goalId
    }
}

public struct Reward: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var name: String
    public var cost: Int
    public var redeemedAt: String?

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                name: String, cost: Int, redeemedAt: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.name = name
        self.cost = cost
        self.redeemedAt = redeemedAt
    }
}

// MARK: - Weekly goals (schema v3, editable entities)

public enum WeeklyGoalCounter: String, Codable, Sendable {
    case focusRounds, recoveryBlocks, coupleBlocks, questsCompleted, linkedBlocks
}

/// A weekly goal. The progress is always derived from the event log for the
/// current ISO week; only the definition (title, counter, target) is stored.
/// Checkable goals are ticked off by hand instead (ticks live in settings).
public struct WeeklyGoal: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var title: String
    public var counter: WeeklyGoalCounter
    /// how many count per week
    public var target: Int
    /// nil (older rows/backups) means false
    public var checkable: Bool?
    /// stable display order
    public var position: Int

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                title: String, counter: WeeklyGoalCounter, target: Int, checkable: Bool? = nil,
                position: Int) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.title = title
        self.counter = counter
        self.target = target
        self.checkable = checkable
        self.position = position
    }
}

// MARK: - Compass (schema v4)

/// The compass ("Mein Warum"). Exactly one entry per person; each of the
/// three fields is editable on its own so a later sync can merge field by
/// field (newer change per field wins).
///
/// The question fields hold the custom wording of the questions above each
/// answer. An empty (or missing, for older exports) question means the
/// default question applies; defaults live in the app's UI layer.
public struct CompassEntry: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var whyStudy: String
    public var wantToReach: String
    public var whatExcited: String
    public var whyStudyQuestion: String
    public var wantToReachQuestion: String
    public var whatExcitedQuestion: String

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                whyStudy: String = "", wantToReach: String = "", whatExcited: String = "",
                whyStudyQuestion: String = "", wantToReachQuestion: String = "",
                whatExcitedQuestion: String = "") {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.whyStudy = whyStudy
        self.wantToReach = wantToReach
        self.whatExcited = whatExcited
        self.whyStudyQuestion = whyStudyQuestion
        self.wantToReachQuestion = wantToReachQuestion
        self.whatExcitedQuestion = whatExcitedQuestion
    }

    // MARK: GRDB persistence

    public init(row: Row) throws {
        id = row["id"] as String? ?? ""
        createdAt = row["createdAt"] as String? ?? ""
        updatedAt = row["updatedAt"] as String? ?? ""
        deletedAt = row["deletedAt"] as String?
        whyStudy = row["whyStudy"] as String? ?? ""
        wantToReach = row["wantToReach"] as String? ?? ""
        whatExcited = row["whatExcited"] as String? ?? ""
        whyStudyQuestion = row["whyStudyQuestion"] as String? ?? ""
        wantToReachQuestion = row["wantToReachQuestion"] as String? ?? ""
        whatExcitedQuestion = row["whatExcitedQuestion"] as String? ?? ""
    }

    public func encode(to container: inout PersistenceContainer) {
        container["id"] = id
        container["createdAt"] = createdAt
        container["updatedAt"] = updatedAt
        container["deletedAt"] = deletedAt
        container["whyStudy"] = whyStudy
        container["wantToReach"] = wantToReach
        container["whatExcited"] = whatExcited
        container["whyStudyQuestion"] = whyStudyQuestion
        container["wantToReachQuestion"] = wantToReachQuestion
        container["whatExcitedQuestion"] = whatExcitedQuestion
    }

    // MARK: JSON (export format, field names from shared/types.ts)

    private enum JSONKeys: String, CodingKey {
        case id, createdAt, updatedAt, deletedAt
        case whyStudy, wantToReach, whatExcited
        case whyStudyQuestion, wantToReachQuestion, whatExcitedQuestion
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: JSONKeys.self)
        id = try container.decode(String.self, forKey: .id)
        createdAt = try container.decode(String.self, forKey: .createdAt)
        updatedAt = try container.decode(String.self, forKey: .updatedAt)
        deletedAt = try container.decodeIfPresent(String.self, forKey: .deletedAt)
        whyStudy = try container.decodeIfPresent(String.self, forKey: .whyStudy) ?? ""
        wantToReach = try container.decodeIfPresent(String.self, forKey: .wantToReach) ?? ""
        whatExcited = try container.decodeIfPresent(String.self, forKey: .whatExcited) ?? ""
        // Older exports (schema v3 and earlier) have no question fields.
        whyStudyQuestion = try container.decodeIfPresent(String.self, forKey: .whyStudyQuestion) ?? ""
        wantToReachQuestion = try container.decodeIfPresent(String.self, forKey: .wantToReachQuestion) ?? ""
        whatExcitedQuestion = try container.decodeIfPresent(String.self, forKey: .whatExcitedQuestion) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: JSONKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(deletedAt, forKey: .deletedAt)
        try container.encode(whyStudy, forKey: .whyStudy)
        try container.encode(wantToReach, forKey: .wantToReach)
        try container.encode(whatExcited, forKey: .whatExcited)
        try container.encode(whyStudyQuestion, forKey: .whyStudyQuestion)
        try container.encode(wantToReachQuestion, forKey: .wantToReachQuestion)
        try container.encode(whatExcitedQuestion, forKey: .whatExcitedQuestion)
    }
}

public enum MilestoneKind: String, Codable, Sendable {
    case semester, exam, job, goal
}

/// A waypoint (semester, exam, job, goal) with an optional done timestamp.
public struct Milestone: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var title: String
    /// YYYY-MM-DD
    public var date: String
    public var kind: MilestoneKind
    /// ISO timestamp once reached, nil before
    public var doneAt: String?

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                title: String, date: String, kind: MilestoneKind, doneAt: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.title = title
        self.date = date
        self.kind = kind
        self.doneAt = doneAt
    }
}

/// A fun task for the "Kleiner Neustart" 15-minute focus round.
public struct FunTask: SoftDeletable, Equatable {
    public var id: String
    public var createdAt: String
    public var updatedAt: String
    public var deletedAt: String?
    public var title: String

    public init(id: String, createdAt: String, updatedAt: String, deletedAt: String? = nil,
                title: String) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.title = title
    }
}

/// One entry of the append-only event log. Mirrors the JSON shape of
/// `shared/types.ts`: only the fields of the concrete event type are set.
public struct EventRecord: Codable, Equatable, Identifiable, Sendable,
                           FetchableRecord, MutablePersistableRecord {
    public var id: String
    public var at: String
    public var type: String
    public var sessionId: String?
    public var questId: String?
    public var habitId: String?
    public var blockId: String?
    public var category: String?
    public var kind: String?
    public var size: String?
    public var cost: Int?
    /// "Kleiner machen": number of new steps (quest_split only).
    public var steps: Int?

    public init(
        id: String, at: String, type: String,
        sessionId: String? = nil, questId: String? = nil, habitId: String? = nil,
        blockId: String? = nil, category: String? = nil, kind: String? = nil,
        size: String? = nil, cost: Int? = nil, steps: Int? = nil
    ) {
        self.id = id
        self.at = at
        self.type = type
        self.sessionId = sessionId
        self.questId = questId
        self.habitId = habitId
        self.blockId = blockId
        self.category = category
        self.kind = kind
        self.size = size
        self.cost = cost
        self.steps = steps
    }

    // JSON encoding omits null fields so the export matches the web format.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(at, forKey: .at)
        try container.encode(type, forKey: .type)
        try encodeIfPresent(sessionId, forKey: .sessionId, container: &container)
        try encodeIfPresent(questId, forKey: .questId, container: &container)
        try encodeIfPresent(habitId, forKey: .habitId, container: &container)
        try encodeIfPresent(blockId, forKey: .blockId, container: &container)
        try encodeIfPresent(category, forKey: .category, container: &container)
        try encodeIfPresent(kind, forKey: .kind, container: &container)
        try encodeIfPresent(size, forKey: .size, container: &container)
        try encodeIfPresent(cost, forKey: .cost, container: &container)
    }

    private func encodeIfPresent<T: Encodable>(_ value: T?, forKey key: CodingKeys,
                                               container: inout KeyedEncodingContainer<CodingKeys>) throws {
        if value != nil { try container.encode(value, forKey: key) }
    }

    private enum CodingKeys: String, CodingKey {
        case id, at, type, sessionId, questId, habitId, blockId, category, kind, size, cost
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        at = try container.decodeIfPresent(String.self, forKey: .at) ?? ""
        type = try container.decode(String.self, forKey: .type)
        sessionId = try container.decodeIfPresent(String.self, forKey: .sessionId)
        questId = try container.decodeIfPresent(String.self, forKey: .questId)
        habitId = try container.decodeIfPresent(String.self, forKey: .habitId)
        blockId = try container.decodeIfPresent(String.self, forKey: .blockId)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        kind = try container.decodeIfPresent(String.self, forKey: .kind)
        size = try container.decodeIfPresent(String.self, forKey: .size)
        cost = try container.decodeIfPresent(Int.self, forKey: .cost)
    }
}

// Explicit table names (GRDB would otherwise derive singular names).
public extension Quest {
    static var databaseTableName: String { "quests" }
}

public extension QuestCategory {
    static var databaseTableName: String { "questCategories" }

    private enum CodingKeys: String, CodingKey {
        case id, createdAt, updatedAt, deletedAt, name, position
    }
}

/// v1-v4 backups have no display order; decoding defaults to 0 and the
/// importer assigns positions from file order.
public extension QuestCategory {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(String.self, forKey: .id),
            createdAt: try container.decode(String.self, forKey: .createdAt),
            updatedAt: try container.decode(String.self, forKey: .updatedAt),
            deletedAt: try container.decodeIfPresent(String.self, forKey: .deletedAt),
            name: try container.decode(String.self, forKey: .name),
            position: try container.decodeIfPresent(Int.self, forKey: .position) ?? 0
        )
    }
}

public extension QuestStep {
    static var databaseTableName: String { "questSteps" }
}

public extension Habit {
    static var databaseTableName: String { "habits" }
}

public extension FocusSession {
    static var databaseTableName: String { "focusSessions" }
}

public extension DistractionNote {
    static var databaseTableName: String { "distractionNotes" }
}

public extension ScheduleBlock {
    static var databaseTableName: String { "scheduleBlocks" }
}

public extension Reward {
    static var databaseTableName: String { "rewards" }
}

public extension WeeklyGoal {
    static var databaseTableName: String { "weeklyGoals" }
}

public extension CompassEntry {
    static var databaseTableName: String { "compassEntries" }
}

public extension Milestone {
    static var databaseTableName: String { "milestones" }
}

public extension FunTask {
    static var databaseTableName: String { "funTasks" }
}

public extension EventRecord {
    static var databaseTableName: String { "events" }
}
