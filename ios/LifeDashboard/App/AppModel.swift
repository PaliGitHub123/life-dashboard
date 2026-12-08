import Foundation
import Observation
@preconcurrency import UserNotifications
import LifeCore

/// Central app state, mirroring the web Pinia stores. All derived values
/// (XP, level, coins, streaks) are computed from the append-only event log.
@MainActor
@Observable
final class AppModel {
    let database: LifeDatabase
    let config: AppConfig

    // web: profile store
    var events: [EventRecord] = []
    // web: quests store
    var quests: [Quest] = []
    var categories: [QuestCategory] = []
    // web: habits store
    var habits: [Habit] = []    // web: schedule store
    var blocks: [ScheduleBlock] = []
    // web: profile rewards
    var rewards: [Reward] = []
    // web: splitPrompts store (kleiner machen prompts, settings entry)
    var splitPrompts: SplitPrompts = SettingsStore.splitPrompts
    // web: weeklyGoals store (schema v3, editable entities)
    var weeklyGoals: [WeeklyGoal] = []
    // web: compass store
    var compassEntry: CompassEntry?
    var milestones: [Milestone] = []
    var funTasks: [FunTask] = []
    // web: focus store
    var session: FocusSession?
    var mode: String
    var notes: [DistractionNote] = []
    var reminders: [String] = []
    var startPromptOpen = false
    var roundComplete = false
    var breakEndsAt: Date?
    var breakEnded = false
    var backupMessage = ""
    var habitNotificationStatus = ""

    private var tickTimer: Timer?
    private var tick = 0

    static let scheduleCategories: [(id: ScheduleCategory, label: String)] = [
        (.uni, "Uni"), (.job, "Job"), (.study, "Lernen"),
        (.recovery, "Erholung"), (.couple, "Zeit zu zweit"),
    ]

    static let weekdayLabels = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]

    init(database: LifeDatabase, config: AppConfig) {
        self.database = database
        self.config = config
        self.mode = config.focus.defaultMode
        self.reminders = SettingsStore.reminders
    }

    // MARK: - Loading and seeding (web: App.vue + seed.ts)

    func load() {
        seedIfEmpty()
        seedWeeklyGoalsIfEmpty()
        deleteExpiredCompletedQuests()
        reloadAll()
        refreshHabitNotifications()
        if let open = try? database.openSession() {
            session = open
            startTicking()
        }
        if let stored = SettingsStore.breakEndsAt {
            breakEndsAt = stored
            if breakRemainingSeconds == 0 {
                breakEndsAt = nil
                breakEnded = true
                SettingsStore.breakEndsAt = nil
            } else {
                startTicking()
            }
        }
    }

    func reloadAll() {
        events = (try? database.allEvents()) ?? []
        quests = (try? database.allQuests()) ?? []
        categories = (try? database.allCategories()) ?? []
        habits = sortHabits((try? database.allHabits()) ?? [])
        blocks = (try? database.allBlocks()) ?? []
        rewards = (try? database.allRewards()) ?? []
        notes = (try? database.allNotes()) ?? []
        weeklyGoals = (try? database.allWeeklyGoals()) ?? []
        compassEntry = (try? database.allCompassEntries())?.first
        milestones = (try? database.allMilestones()) ?? []
        funTasks = (try? database.allFunTasks()) ?? []
    }

    /// Habits in display order: the manually reordered ids from
    /// SettingsStore.habitOrder first (in order), the rest by creation date
    /// (web: habits store `sortHabits`).
    private func sortHabits(_ all: [Habit]) -> [Habit] {
        let order = SettingsStore.habitOrder
        return all.sorted { a, b in
            let indexA = order.firstIndex(of: a.id)
            let indexB = order.firstIndex(of: b.id)
            if let indexA, let indexB { return indexA < indexB }
            if indexA != nil { return true }
            if indexB != nil { return false }
            return a.createdAt < b.createdAt
        }
    }

    /// Moves a habit to the given index in the display order and stores the
    /// full id list in UserDefaults (web: habits store `moveHabit`).
    func moveHabit(_ habitId: String, to index: Int) {
        var ids = habits.map(\.id)
        guard let from = ids.firstIndex(of: habitId) else { return }
        let target = min(max(0, index), ids.count - 1)
        guard target != from else { return }
        let moved = ids.remove(at: from)
        ids.insert(moved, at: target)
        SettingsStore.habitOrder = ids
        reloadAll()
    }

    /// Seeds the weekly plan sample data on first start (web: seed.ts).
    private func seedIfEmpty() {
        guard !SettingsStore.seeded else { return }
        let today = Dates.dateKey(Date())
        let monday = Dates.weekStart(today)
        for entry in Self.weeklyPlanTemplate {
            let date = Dates.addDays(monday, entry.weekday - 1)
            let block = ScheduleBlock(
                id: Identities.newId(), createdAt: Dates.nowIso(), updatedAt: Dates.nowIso(),
                date: date, start: entry.start, end: entry.end, category: entry.category,
                title: entry.title, tentative: entry.tentative
            )
            _ = try? database.write { try Repo.create(block, in: $0) }
        }
        SettingsStore.seeded = true
    }

    static let weeklyPlanTemplate: [(weekday: Int, start: String, end: String, category: ScheduleCategory, title: String?, tentative: Bool)] = [
        (1, "08:15", "11:45", .uni, nil, false),
        (1, "12:30", "18:30", .job, nil, true),
        (2, "08:15", "13:15", .uni, nil, false),
        (2, "14:00", "17:00", .job, nil, true),
        (3, "11:45", "17:15", .uni, nil, false),
        (4, "08:15", "14:00", .uni, "oder 12:30-15:00 (wechselt)", false),
        (4, "15:30", "18:30", .job, nil, true),
        (5, "08:15", "15:30", .uni, nil, false),
    ]

    // MARK: - Profile (web: profile store)

    var xp: Int { XP.total(events, config: config) }
    var level: Level.Info { Level.info(xp: xp, config: config) }
    var coins: Int { XP.coinBalance(events, config: config) }

    var focusStreak: Int {
        Streaks.dayStreak(events: events, match: Streaks.isFocusActivity, today: Dates.dateKey(Date()))
    }

    var recoveryStreak: Int {
        Streaks.dayStreak(events: events, match: Streaks.isRecoveryActivity, today: Dates.dateKey(Date()))
    }

    var coupleStreak: Int {
        Streaks.dayStreak(events: events, match: Streaks.isCoupleActivity, today: Dates.dateKey(Date()))
    }

    /// Soft-deletes completed quests whose next-day 4 AM deadline has passed
    /// (web: quests store `deleteExpiredCompleted`). The quest_completed
    /// events stay in the log, so XP and stats are unaffected.
    func deleteExpiredCompletedQuests() {
        let now = Date()
        let all = (try? database.allQuests()) ?? []
        let stale = all.filter { quest in
            guard let completedAt = quest.completedAt else { return false }
            return isCompletedQuestExpired(completedAt: completedAt, now: now)
        }
        guard !stale.isEmpty else { return }
        for quest in stale {
            let steps = (try? database.openSteps(questId: quest.id)) ?? []
            _ = try? database.write { database in
                try Repo.softDelete(quest, in: database)
                for step in steps { try Repo.softDelete(step, in: database) }
            }
        }
        reloadAll()
    }

    // MARK: - Quests (web: quests store)

    var openQuests: [Quest] {
        quests
            .filter { $0.completedAt == nil }
            .sorted {
                ($0.dueDate ?? "9999", $0.createdAt) < ($1.dueDate ?? "9999", $1.createdAt)
            }
    }

    var completedQuests: [Quest] {
        quests.filter { $0.completedAt != nil }
            .sorted { $0.completedAt ?? "" > $1.completedAt ?? "" }
    }

    @discardableResult
    func addQuest(title: String, size: QuestSize, dueDate: String?, categoryId: String?) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        let quest = Quest(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            title: trimmed, size: size, categoryId: categoryId, dueDate: dueDate
        )
        _ = try? database.write { try Repo.create(quest, in: $0) }
        reloadAll()
        return true
    }

    func updateQuest(_ quest: Quest, title: String, size: QuestSize, dueDate: String?, categoryId: String?) {
        var updated = quest
        updated.title = title.trimmingCharacters(in: .whitespaces)
        updated.size = size
        updated.dueDate = dueDate
        updated.categoryId = categoryId
        _ = try? database.write { try Repo.update(updated, in: $0) }
        reloadAll()
    }

    func moveQuest(_ questId: String, to categoryId: String?) {
        guard var quest = quests.first(where: { $0.id == questId }) else { return }
        if let categoryId, !categories.contains(where: { $0.id == categoryId }) { return }
        quest.categoryId = categoryId
        _ = try? database.write { try Repo.update(quest, in: $0) }
        reloadAll()
    }

    @discardableResult
    func addCategory(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 80 else { return false }
        if categories.contains(where: { $0.name.lowercased() == trimmed.lowercased() }) { return false }
        let position = (categories.map(\.position).max() ?? -1) + 1
        let category = QuestCategory(id: Identities.newId(), createdAt: "", updatedAt: "", name: trimmed, position: position)
        _ = try? database.write { try Repo.create(category, in: $0) }
        reloadAll()
        return true
    }

    /// Moves a category to the given index in the display order and renumbers
    /// every affected category (web: quests store `moveCategory`).
    func moveCategory(_ categoryId: String, to index: Int) {
        var ordered = categories
        guard let from = ordered.firstIndex(where: { $0.id == categoryId }) else { return }
        let target = min(max(0, index), ordered.count - 1)
        guard target != from else { return }
        let moved = ordered.remove(at: from)
        ordered.insert(moved, at: target)
        _ = try? database.write { database in
            for (position, var category) in ordered.enumerated() {
                guard category.position != position else { continue }
                category.position = position
                try Repo.update(category, in: database)
            }
        }
        reloadAll()
    }

    func deleteCategory(_ category: QuestCategory) {
        _ = try? database.write { database in
            for quest in quests where quest.categoryId == category.id {
                var updated = quest
                updated.categoryId = nil
                try Repo.update(updated, in: database)
            }
            try Repo.softDelete(category, in: database)
        }
        reloadAll()
    }

    func deleteQuest(_ quest: Quest) {
        let steps = (try? database.openSteps(questId: quest.id)) ?? []
        _ = try? database.write { database in
            try Repo.softDelete(quest, in: database)
            for step in steps { try Repo.softDelete(step, in: database) }
        }
        reloadAll()
    }

    /// "Kleiner machen": prepends the split steps to the quest's existing
    /// ones and logs a quest_split event. Splitting itself gives no XP
    /// (web: quests store `splitQuest`).
    func splitQuest(_ quest: Quest, firstStep: String, followUps: [String]) {
        let titles = splitSteps(firstStep: firstStep, followUps: followUps)
        guard !titles.isEmpty else { return }
        let existing = (try? database.openSteps(questId: quest.id)) ?? []
        _ = try? database.write { database in
            for (index, var step) in existing.enumerated() {
                step.position = titles.count + index
                try Repo.update(step, in: database)
            }
            for (index, title) in titles.enumerated() {
                let step = QuestStep(
                    id: Identities.newId(), createdAt: "", updatedAt: "",
                    questId: quest.id, title: title, done: false, position: index
                )
                try Repo.create(step, in: database)
            }
            try Repo.appendEvent(
                EventRecord(id: Identities.newId(), at: Dates.nowIso(), type: "quest_split",
                            questId: quest.id, steps: titles.count),
                in: database
            )
        }
        reloadAll()
    }

    func completeQuest(_ quest: Quest) {
        let now = Dates.nowIso()
        var updated = quest
        updated.completedAt = now
        let alreadyCounted = (try? database.eventExists(type: "quest_completed", field: "questId", value: quest.id)) ?? false
        _ = try? database.write { database in
            try Repo.update(updated, in: database)
            if !alreadyCounted {
                try Repo.appendEvent(
                    EventRecord(id: Identities.newId(), at: now, type: "quest_completed",
                                questId: quest.id, size: quest.size.rawValue),
                    in: database
                )
            }
        }
        reloadAll()
    }

    func reopenQuest(_ quest: Quest) {
        var updated = quest
        updated.completedAt = nil
        _ = try? database.write { try Repo.update(updated, in: $0) }
        reloadAll()
    }

    // MARK: - Habits (web: habits store)

    func checksFor(_ habitId: String) -> [EventRecord] {
        events.filter { $0.type == "habit_checked" && $0.habitId == habitId }
    }

    func jokersUsedThisWeek(_ habitId: String) -> Int {
        let week = Dates.isoWeekId(Dates.dateKey(Date()))
        return events.filter {
            $0.type == "joker_used" && $0.habitId == habitId
                && Dates.isoWeekId(Dates.dateKey(iso: $0.at)) == week
        }.count
    }

    func checkedToday(_ habitId: String) -> Bool {
        let today = Dates.dateKey(Date())
        return checksFor(habitId).contains { Dates.dateKey(iso: $0.at) == today }
    }

    func streakFor(_ habit: Habit) -> Int {
        Streaks.habitStreak(Streaks.HabitStreakInput(habit: habit, events: events, today: Dates.dateKey(Date())))
    }

    func isDueToday(_ habit: Habit) -> Bool {
        if habit.type == .weekdays { return habit.weekdays.contains(Dates.weekday(Dates.dateKey(Date()))) }
        return true
    }

    var habitsToday: [Habit] { habits.filter(isDueToday) }

    func addHabit(name: String, type: HabitType, weekdays: [Int], targetPerWeek: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let habit = Habit(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            name: trimmed, type: type, weekdays: weekdays, targetPerWeek: targetPerWeek
        )
        _ = try? database.write { try Repo.create(habit, in: $0) }
        reloadAll()
        refreshHabitNotifications()
    }

    func deleteHabit(_ habit: Habit) {
        _ = try? database.write { try Repo.softDelete(habit, in: $0) }
        reloadAll()
        refreshHabitNotifications()
    }

    /// Checking is idempotent per day; the XP event goes out only once.
    func checkHabit(_ habit: Habit) {
        guard !checkedToday(habit.id) else { return }
        _ = try? database.write {
            try Repo.appendEvent(
                EventRecord(id: Identities.newId(), at: Dates.nowIso(), type: "habit_checked", habitId: habit.id),
                in: $0
            )
        }
        reloadAll()
        refreshHabitNotifications()
    }

    func useJoker(_ habit: Habit) {
        guard jokersUsedThisWeek(habit.id) == 0 else { return }
        _ = try? database.write {
            try Repo.appendEvent(
                EventRecord(id: Identities.newId(), at: Dates.nowIso(), type: "joker_used", habitId: habit.id),
                in: $0
            )
        }
        reloadAll()
    }

    // MARK: - Schedule (web: schedule store)

    func blocksForDate(_ date: String) -> [ScheduleBlock] {
        blocks.filter { $0.date == date }.sorted { $0.start < $1.start }
    }

    func addBlock(date: String, start: String, end: String, category: ScheduleCategory,
                  title: String?, tentative: Bool, repeatRule: ScheduleRepeat, color: String?,
                  goalId: String?) {
        let block = ScheduleBlock(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            date: date, start: start, end: end, category: category,
            title: title, tentative: tentative, repeat: repeatRule, color: color, goalId: goalId
        )
        _ = try? database.write { try Repo.create(block, in: $0) }
        reloadAll()
    }

    func updateBlock(_ block: ScheduleBlock, date: String, start: String, end: String,
                     category: ScheduleCategory, title: String?, repeatRule: ScheduleRepeat, color: String?,
                     goalId: String?) {
        var updated = block
        updated.date = date
        updated.start = start
        updated.end = end
        updated.category = category
        updated.title = title
        updated.repeat = repeatRule
        updated.color = color
        updated.goalId = goalId
        _ = try? database.write { try Repo.update(updated, in: $0) }
        reloadAll()
    }

    func updateBlock(_ id: String, tentative: Bool) {
        guard var updated = blocks.first(where: { $0.id == id }) else { return }
        updated.tentative = tentative
        _ = try? database.write { try Repo.update(updated, in: $0) }
        reloadAll()
    }

    func deleteBlock(_ id: String) {
        guard let block = blocks.first(where: { $0.id == id }) else { return }
        _ = try? database.write { try Repo.softDelete(block, in: $0) }
        reloadAll()
    }

    /// Creates occurrences of repeating blocks in the visible range (idempotent).
    func materializeRepeats(_ rangeStart: String, _ rangeEnd: String) {
        let origins = blocks.filter { $0.repeat != .none && $0.repeatOf == nil }
        var created = false
        for origin in origins {
            guard origin.date <= rangeEnd else { continue }
            let step = origin.repeat == .biweekly ? 14 : 7
            var k = 1
            while true {
                let date = Dates.addDays(origin.date, k * step)
                if date > rangeEnd { break }
                k += 1
                if date < rangeStart { continue }
                if blocks.contains(where: { $0.repeatOf == origin.id && $0.date == date }) { continue }
                let occurrence = ScheduleBlock(
                    id: Identities.newId(), createdAt: Dates.nowIso(), updatedAt: Dates.nowIso(),
                    date: date, start: origin.start, end: origin.end, category: origin.category,
                    title: origin.title, repeatOf: origin.id, color: origin.color, goalId: origin.goalId
                )
                _ = try? database.write { try Repo.create(occurrence, in: $0) }
                created = true
            }
        }
        if created { reloadAll() }
    }

    /// Toggles done and records the new state in the append-only event log.
    func toggleDone(_ block: ScheduleBlock) {
        var updated = block
        updated.done.toggle()
        // Recovery/couple blocks count for their categories; blocks linked to
        // a weekly goal always log their state, whatever the category.
        let logsState = block.category == .recovery || block.category == .couple || block.goalId != nil
        _ = try? database.write { database in
            try Repo.update(updated, in: database)
            if logsState {
                try Repo.appendEvent(
                    EventRecord(
                        id: Identities.newId(),
                        at: Dates.nowIso(),
                        type: updated.done ? "schedule_block_completed" : "schedule_block_uncompleted",
                        blockId: block.id,
                        category: block.category.rawValue
                    ),
                    in: database
                )
            }
        }
        reloadAll()
    }

    // MARK: - Rewards (web: profile store)

    func addReward(name: String, cost: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, cost >= 1 else { return }
        let reward = Reward(id: Identities.newId(), createdAt: "", updatedAt: "", name: trimmed, cost: cost)
        _ = try? database.write { try Repo.create(reward, in: $0) }
        reloadAll()
    }

    func redeemReward(_ reward: Reward) {
        guard reward.redeemedAt == nil, coins >= reward.cost else { return }
        var updated = reward
        updated.redeemedAt = Dates.nowIso()
        _ = try? database.write { database in
            try Repo.update(updated, in: database)
            try Repo.appendEvent(
                EventRecord(id: Identities.newId(), at: Dates.nowIso(), type: "reward_redeemed",
                            cost: reward.cost),
                in: database
            )
        }
        reloadAll()
    }

    func deleteReward(_ reward: Reward) {
        _ = try? database.write { try Repo.softDelete(reward, in: $0) }
        reloadAll()
    }

    // MARK: - Kleiner machen prompts (web: splitPrompts store)

    func saveSplitPrompts(_ prompts: SplitPrompts) {
        let normalized = prompts.normalized(over: SettingsStore.defaultSplitPrompts)
        SettingsStore.splitPrompts = normalized
        splitPrompts = normalized
    }

    func resetSplitPrompts() {
        SettingsStore.resetSplitPrompts()
        splitPrompts = SettingsStore.splitPrompts
    }

    // MARK: - Focus (web: focus store)

    var tickCounter: Int { tick }

    static let habitReminderMessages = [
        "Ein kurzer Moment für deine Habits? Hak ab, was du heute schon geschafft hast.",
        "Deine Routinen warten auf dich. Schau kurz bei deinen Habits vorbei.",
        "Wie läuft dein Tag? Denk daran, deine Habits abzuhaken.",
        "Kleine Schritte zählen. Welche Habits hast du heute schon erledigt?",
        "Nimm dir kurz Zeit für deine Routinen und hake deine Habits ab.",
    ]

    func configureHabitReminder(enabled: Bool, hour: Int, minute: Int) async -> Bool {
        guard enabled else {
            SettingsStore.habitReminderEnabled = false
            refreshHabitNotifications()
            habitNotificationStatus = ""
            return true
        }

        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
            guard granted else {
                SettingsStore.habitReminderEnabled = false
                refreshHabitNotifications()
                habitNotificationStatus = "Erlaube Mitteilungen in den iOS-Einstellungen, um Erinnerungen zu erhalten."
                return false
            }
        } catch {
            SettingsStore.habitReminderEnabled = false
            refreshHabitNotifications()
            habitNotificationStatus = "Mitteilungen konnten nicht eingerichtet werden."
            return false
        }

        SettingsStore.habitReminderEnabled = true
        SettingsStore.habitReminderHour = min(23, max(0, hour))
        SettingsStore.habitReminderMinute = min(59, max(0, minute))
        refreshHabitNotifications()
        habitNotificationStatus = habits.isEmpty
            ? "Erinnerung aktiv. Lege Habits an, damit passende Tage erinnert werden."
            : "Erinnerung aktiv. Sie erscheint an Tagen mit offenen Habits."
        return true
    }

    private func refreshHabitNotifications() {
        let center = UNUserNotificationCenter.current()
        let prefix = "habit-check-reminder-"
        guard SettingsStore.habitReminderEnabled else {
            center.getPendingNotificationRequests { requests in
                center.removePendingNotificationRequests(
                    withIdentifiers: requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
                )
            }
            SettingsStore.habitReminderBodies = [:]
            return
        }

        let today = Dates.dateKey(Date())
        let calendar = Calendar.current
        let hour = SettingsStore.habitReminderHour
        let minute = SettingsStore.habitReminderMinute
        let eligibleDates = (0..<30).compactMap { offset -> (key: String, date: Date)? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: Date())) else {
                return nil
            }
            let key = Dates.dateKey(date)
            let dueHabits = habits.filter { habit in
                guard isHabitScheduled(habit, on: key) else { return false }
                return offset != 0 || !checkedToday(habit.id)
            }
            guard !dueHabits.isEmpty else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: date)
            components.hour = hour
            components.minute = minute
            guard let fireDate = calendar.date(from: components), fireDate > Date() else { return nil }
            return (key, fireDate)
        }

        var bodies = SettingsStore.habitReminderBodies.filter { $0.key >= today }
        let previousBody = SettingsStore.habitReminderBodies
            .filter { $0.key < today }
            .max(by: { $0.key < $1.key })?.value
        var lastBody = previousBody
        for item in eligibleDates {
            if let body = bodies[item.key] {
                lastBody = body
            } else {
                let choices = Self.habitReminderMessages.filter { $0 != lastBody }
                let body = (choices.isEmpty ? Self.habitReminderMessages : choices).randomElement()
                    ?? Self.habitReminderMessages[0]
                bodies[item.key] = body
                lastBody = body
            }
        }
        SettingsStore.habitReminderBodies = bodies
        let scheduledBodies = bodies

        center.getPendingNotificationRequests { requests in
            center.removePendingNotificationRequests(
                withIdentifiers: requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            )
            for item in eligibleDates {
                guard let body = scheduledBodies[item.key] else { continue }
                let content = UNMutableNotificationContent()
                content.title = "Deine Habits"
                content.body = body
                content.sound = .default
                var components = calendar.dateComponents([.year, .month, .day], from: item.date)
                components.hour = hour
                components.minute = minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: prefix + item.key,
                    content: content,
                    trigger: trigger
                )
                center.add(request)
            }
        }
    }

    private func isHabitScheduled(_ habit: Habit, on date: String) -> Bool {
        if habit.type == .weekdays {
            return habit.weekdays.contains(Dates.weekday(date))
        }
        let week = Dates.isoWeekId(date)
        let checks = checksFor(habit.id).filter { Dates.isoWeekId(Dates.dateKey(iso: $0.at)) == week }.count
        return checks < habit.targetPerWeek
    }

    var elapsedSeconds: Int {
        guard let session else { return 0 }
        _ = tick
        let started = Dates.parseIso(session.startedAt) ?? Date()
        return max(0, Int(Date().timeIntervalSince(started)))
    }

    var roundMinutes: Int { config.focus.modes[mode]?.focus ?? 15 }
    var breakMinutes: Int { config.focus.modes[mode]?.break ?? 5 }

    var isRoundComplete: Bool { elapsedSeconds >= roundMinutes * 60 }
    var isMiniReached: Bool { elapsedSeconds >= config.focus.miniStartMinutes * 60 }

    var breakRemainingSeconds: Int {
        guard let breakEndsAt else { return 0 }
        _ = tick
        return max(0, Int(ceil(breakEndsAt.timeIntervalSinceNow)))
    }

    var openNotes: [DistractionNote] { notes.filter { !$0.resolved } }

    func requestStart() {
        guard session == nil else { return }
        breakEnded = false
        startPromptOpen = true
    }

    func dismissStartPrompt() {
        startPromptOpen = false
    }

    /// Local notification at the end of a round or break (permission on first start).
    private func scheduleNotification(in seconds: Int, title: String, body: String, identifier: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
            center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }

    private func cancelNotifications() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["focus-round-end", "focus-break-end"])
    }

    func start() {
        guard session == nil else { return }
        let now = Dates.nowIso()
        let newSession = FocusSession(id: Identities.newId(), createdAt: now, updatedAt: now, startedAt: now)
        _ = try? database.write { try Repo.create(newSession, in: $0) }
        session = newSession
        startPromptOpen = false
        breakEnded = false
        startTicking()
        scheduleNotification(
            in: roundMinutes * 60,
            title: "Fokusrunde voll",
            body: "\(roundMinutes) Minuten sind um. Zeit für eine Pause.",
            identifier: "focus-round-end"
        )
    }

    func finish() {
        guard let active = session else { return }
        stopTicking()
        cancelNotifications()
        let minutes = Double(elapsedSeconds) / 60
        let kind: FocusKind = isRoundComplete ? (mode == "25/5" ? .round25 : .round15) : .mini
        let counted = isMiniReached
        let endedAt = Dates.nowIso()
        var updated = active
        updated.endedAt = endedAt
        updated.kind = kind
        updated.minutes = minutes
        updated.counted = counted
        _ = try? database.write { database in
            try Repo.update(updated, in: database)
            if counted {
                try Repo.appendEvent(
                    EventRecord(id: Identities.newId(), at: endedAt, type: "focus_session_completed",
                                sessionId: active.id, kind: kind.rawValue),
                    in: database
                )
            }
        }
        session = nil
        reloadAll()
    }

    func startBreak() {
        finish()
        roundComplete = false
        let endsAt = Date().addingTimeInterval(TimeInterval(breakMinutes * 60))
        breakEndsAt = endsAt
        SettingsStore.breakEndsAt = endsAt
        startTicking()
        scheduleNotification(
            in: breakMinutes * 60,
            title: "Pause vorbei",
            body: "Bereit für die nächste Runde?",
            identifier: "focus-break-end"
        )
    }

    func skipBreak() {
        breakEndsAt = nil
        breakEnded = false
        SettingsStore.breakEndsAt = nil
        cancelNotifications()
        if session == nil { stopTicking() }
    }

    func dismissRoundComplete() {
        roundComplete = false
    }

    func dismissBreakEnded() {
        breakEnded = false
        if session == nil && breakEndsAt == nil { stopTicking() }
    }

    func addNote(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let note = DistractionNote(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            sessionId: session?.id, text: trimmed
        )
        _ = try? database.write { try Repo.create(note, in: $0) }
        notes = (try? database.allNotes()) ?? []
    }

    func resolveNote(_ note: DistractionNote) {
        var updated = note
        updated.resolved = true
        _ = try? database.write { try Repo.update(updated, in: $0) }
        notes = (try? database.allNotes()) ?? []
    }

    func saveReminders(_ value: [String]) {
        let normalized = FocusReminders.normalize(value)
        reminders = normalized
        SettingsStore.reminders = normalized
    }

    var allRemindersChecked = false

    private func startTicking() {
        guard tickTimer == nil else { return }
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.tick += 1
                if self.breakEndsAt != nil && self.breakRemainingSeconds == 0 {
                    self.breakEndsAt = nil
                    self.breakEnded = true
                    SettingsStore.breakEndsAt = nil
                }
                if self.isRoundComplete && self.session != nil && !self.roundComplete {
                    self.roundComplete = true
                }
            }
        }
    }

    private func stopTicking() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    func formatElapsed(_ totalSeconds: Int) -> String {
        String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }

    // MARK: - Weekly goals (web: weeklyGoals store)

    /// Seeds the standard weekly goals on first start (web: seedWeeklyGoalsIfEmpty).
    private func seedWeeklyGoalsIfEmpty() {
        // Web checks the raw table (deleted included) before seeding.
        let alreadySeeded = (try? database.anyWeeklyGoalExists()) ?? true
        guard !alreadySeeded else { return }
        _ = try? database.write { database in
            try Repo.create(
                WeeklyGoal(id: Identities.newId(), createdAt: "", updatedAt: "",
                           title: "Fokusrunden", counter: .focusRounds,
                           target: config.weeklyGoals.focusRounds, position: 0),
                in: database
            )
            try Repo.create(
                WeeklyGoal(id: Identities.newId(), createdAt: "", updatedAt: "",
                           title: "Erholung", counter: .recoveryBlocks,
                           target: config.weeklyGoals.recoveryBlocks, position: 1),
                in: database
            )
        }
    }

    func addWeeklyGoal(title: String, counter: WeeklyGoalCounter, target: Int, checkable: Bool) {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 40, (1...50).contains(target) else { return }
        let position = (weeklyGoals.map { $0.position }.max() ?? -1) + 1
        let goal = WeeklyGoal(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            title: trimmed, counter: counter, target: target, checkable: checkable, position: position
        )
        _ = try? database.write { try Repo.create(goal, in: $0) }
        reloadAll()
    }

    func updateWeeklyGoal(_ goal: WeeklyGoal, title: String, counter: WeeklyGoalCounter, target: Int, checkable: Bool) {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 40, (1...50).contains(target) else { return }
        var updated = goal
        updated.title = trimmed
        updated.counter = counter
        updated.target = target
        updated.checkable = checkable
        _ = try? database.write { try Repo.update(updated, in: $0) }
        reloadAll()
    }

    func deleteWeeklyGoal(_ goal: WeeklyGoal) {
        _ = try? database.write { try Repo.softDelete(goal, in: $0) }
        reloadAll()
    }

    /// Sets how many units of a checkable goal are ticked off in a week
    /// (web: weeklyGoals store `setChecks`; lives in UserDefaults, not in backups).
    /// The revision counter makes the change observable for the views.
    private(set) var weeklyGoalChecksRevision = 0

    func setWeeklyGoalChecks(goalId: String, weekStart: String, count: Int) {
        var checks = SettingsStore.weeklyGoalChecks
        checks[ScheduleProgress.checksKey(goalId: goalId, weekStart: weekStart)] = max(0, count)
        SettingsStore.weeklyGoalChecks = checks
        weeklyGoalChecksRevision += 1
    }

    /// Weekly goal progress (web: rules/weeklyGoalProgress.ts).
    private func weeklyGoalDone(goal: WeeklyGoal, today: String) -> Int {
        _ = weeklyGoalChecksRevision
        let first = Dates.weekStart(today)
        let last = Dates.addDays(first, 6)
        return ScheduleProgress.weeklyGoalDone(
            goal: goal,
            events: events,
            blocks: blocks,
            checks: SettingsStore.weeklyGoalChecks,
            from: first,
            to: last
        )
    }

    /// Web: `goals` computed in WeekView.vue — goals with their weekly progress.
    func weeklyGoalProgress(today: String) -> [(goal: WeeklyGoal, done: Int)] {
        weeklyGoals.map { goal in
            (goal: goal, done: weeklyGoalDone(goal: goal, today: today))
        }
    }

    /// Web: `forecast` computed in TodayView.vue — Wochenziel-Prognose.
    var goalForecast: GoalForecastRule.Forecast {
        let today = Dates.dateKey(Date())
        return GoalForecastRule.forecast(
            today: today,
            goals: weeklyGoals.map { goal in
                GoalForecastRule.Input(
                    title: goal.title,
                    target: goal.target,
                    done: weeklyGoalDone(goal: goal, today: today)
                )
            }
        )
    }

    /// Web: `forecastLine(item)` in TodayView.vue.
    static func forecastLine(_ item: GoalForecastRule.Item) -> String {
        if item.daysLeft == 1 {
            return "Noch \(item.remaining) von \(item.target) \(item.title), alle heute."
        }
        return "Noch \(item.remaining) von \(item.target) \(item.title), \(item.perDay) pro Tag bis Sonntag."
    }

    // MARK: - Welcome back (web: compassWelcome + TodayView)

    var welcomeBack: CompassWelcomeRule.WelcomeBackState {
        CompassWelcomeRule.welcomeBack(events: events, today: Dates.dateKey(Date()))
    }

    /// "Alle auf später verschieben": removes the due dates of all open quests
    /// due today or earlier. No XP deduction — postponing is free.
    func postponeAllQuests() {
        let due = CompassWelcomeRule.questsDueUntil(quests: quests, today: Dates.dateKey(Date()))
        guard !due.isEmpty else { return }
        _ = try? database.write { database in
            for quest in due {
                var updated = quest
                updated.dueDate = nil
                try Repo.update(updated, in: database)
            }
        }
        reloadAll()
    }

    // MARK: - Compass (web: compass store)

    enum CompassField: String {
        case whyStudy, wantToReach, whatExcited
        case whyStudyQuestion, wantToReachQuestion, whatExcitedQuestion
    }

    /// Saves a single field of the compass entry (answer or custom question)
    /// so a later sync can merge field by field (newer change per field wins).
    /// Creates the entry lazily.
    func saveCompassField(_ field: CompassField, text: String) {
        _ = try? database.write { database in
            if let entry = compassEntry {
                var updated = entry
                switch field {
                case .whyStudy: updated.whyStudy = text
                case .wantToReach: updated.wantToReach = text
                case .whatExcited: updated.whatExcited = text
                case .whyStudyQuestion: updated.whyStudyQuestion = text
                case .wantToReachQuestion: updated.wantToReachQuestion = text
                case .whatExcitedQuestion: updated.whatExcitedQuestion = text
                }
                try Repo.update(updated, in: database)
            } else {
                var newEntry = CompassEntry(id: Identities.newId(), createdAt: "", updatedAt: "")
                switch field {
                case .whyStudy: newEntry.whyStudy = text
                case .wantToReach: newEntry.wantToReach = text
                case .whatExcited: newEntry.whatExcited = text
                case .whyStudyQuestion: newEntry.whyStudyQuestion = text
                case .wantToReachQuestion: newEntry.wantToReachQuestion = text
                case .whatExcitedQuestion: newEntry.whatExcitedQuestion = text
                }
                compassEntry = try Repo.create(newEntry, in: database)
            }
        }
        reloadAll()
    }

    /// The next open milestone in chronological order; done ones are skipped.
    var nextMilestone: Milestone? {
        milestones.first { $0.doneAt == nil }
    }

    @discardableResult
    func addMilestone(title: String, date: String, kind: MilestoneKind) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        let milestone = Milestone(
            id: Identities.newId(), createdAt: "", updatedAt: "",
            title: trimmed, date: date, kind: kind, doneAt: nil
        )
        _ = try? database.write { try Repo.create(milestone, in: $0) }
        reloadAll()
        return true
    }

    func setMilestoneDone(_ milestone: Milestone, done: Bool) {
        var updated = milestone
        updated.doneAt = done ? Dates.nowIso() : nil
        _ = try? database.write { try Repo.update(updated, in: $0) }
        reloadAll()
    }

    func deleteMilestone(_ milestone: Milestone) {
        _ = try? database.write { try Repo.softDelete(milestone, in: $0) }
        reloadAll()
    }

    @discardableResult
    func addFunTask(title: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 80 else { return false }
        let task = FunTask(id: Identities.newId(), createdAt: "", updatedAt: "", title: trimmed)
        _ = try? database.write { try Repo.create(task, in: $0) }
        reloadAll()
        return true
    }

    func deleteFunTask(_ task: FunTask) {
        _ = try? database.write { try Repo.softDelete(task, in: $0) }
        reloadAll()
    }

    /// "Kleiner Neustart": picks a random fun task and starts a 15-minute
    /// focus round without obligation. Returns nil when the list is empty.
    func startRestart() -> FunTask? {
        guard let task = funTasks.randomElement() else { return nil }
        mode = "15/5"
        start()
        return task
    }

    /// Compass stats ("Das habe ich schon geschafft"), computed on demand.
    func compassStats() -> CompassStatsRule.Stats {
        CompassStatsRule.stats(
            events: events,
            sessions: (try? database.allSessions()) ?? [],
            habits: habits,
            today: Dates.dateKey(Date())
        )
    }

    // MARK: - Backup (web: services/backup.ts)

    func exportJson() -> String? {
        guard let file = try? Backup.exportData(database, config: config, focusReminders: reminders),
              let data = try? Backup.encode(file) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func importJson(_ text: String) -> Bool {
        guard let data = text.data(using: .utf8),
              let file = try? Backup.decode(data) else {
            backupMessage = "Datei konnte nicht gelesen werden."
            return false
        }
        do {
            _ = try Backup.importData(file, into: database) { joined in
                saveReminders(joined.components(separatedBy: "\n"))
            }
            reloadAll()
            refreshHabitNotifications()
            backupMessage = "Import erfolgreich."
            return true
        } catch Backup.BackupError.schemaMismatch {
            backupMessage = "Nicht unterstützte Schema-Version."
            return false
        } catch {
            backupMessage = "Import fehlgeschlagen."
            return false
        }
    }
}

/// UserDefaults-backed settings (web: settings table entries not part of export).
@MainActor
enum SettingsStore {
    static var seeded: Bool {
        get { UserDefaults.standard.bool(forKey: "seeded") }
        set { UserDefaults.standard.set(newValue, forKey: "seeded") }
    }

    static var breakEndsAt: Date? {
        get { UserDefaults.standard.object(forKey: "focusBreakEnds") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "focusBreakEnds") }
    }

    static var reminders: [String] {
        get {
            let stored = UserDefaults.standard.stringArray(forKey: "focusReminders")
            return FocusReminders.normalize(stored)
        }
        set { UserDefaults.standard.set(newValue, forKey: "focusReminders") }
    }

    /// Ticks of checkable weekly goals, keyed "<goalId>|<weekStart>"
    /// (web: settings entry "weeklyGoalChecks"; not part of backups).
    static var weeklyGoalChecks: [String: Int] {
        get {
            guard let data = UserDefaults.standard.data(forKey: "weeklyGoalChecks") else { return [:] }
            return (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
        }
        set {
            UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "weeklyGoalChecks")
        }
    }

    static var habitReminderEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "habitReminderEnabled") }
        set { UserDefaults.standard.set(newValue, forKey: "habitReminderEnabled") }
    }

    static var habitReminderHour: Int {
        get {
            UserDefaults.standard.object(forKey: "habitReminderHour") == nil
                ? 8
                : UserDefaults.standard.integer(forKey: "habitReminderHour")
        }
        set { UserDefaults.standard.set(newValue, forKey: "habitReminderHour") }
    }

    static var habitReminderMinute: Int {
        get { UserDefaults.standard.integer(forKey: "habitReminderMinute") }
        set { UserDefaults.standard.set(newValue, forKey: "habitReminderMinute") }
    }

    static var habitReminderBodies: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: "habitReminderBodies") as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "habitReminderBodies") }
    }

    /// Manually reordered habit ids; habits not listed keep their creation order.
    static var habitOrder: [String] {
        get { UserDefaults.standard.stringArray(forKey: "habitOrder") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "habitOrder") }
    }

    /// The bundled prompts from `shared/content/split-prompts.json`.
    static var defaultSplitPrompts: SplitPrompts {
        guard let url = Bundle.main.url(forResource: "split-prompts", withExtension: "json"),
              let prompts = try? SplitPrompts.load(from: url) else {
            return SplitPrompts(
                question1: .init(
                    text: "Was wäre der allererste Handgriff?",
                    suggestions: ["Datei oder Buch öffnen", "Titel schreiben", "Material bereitlegen", "Aufgabe einmal durchlesen"]
                ),
                question2: .init(text: "Dauert das weniger als 2 Minuten?", yes: "Ja, passt",
                                 smaller: "Noch kleiner", smallerPrompt: "Was kommt davor?", maxSmaller: 2),
                question3: .init(text: "Was käme danach?", skip: "Überspringen", maxFollowUps: 2),
                result: .init(title: "Dein erster Schritt", start: "5 Minuten starten", done: "Fertig")
            )
        }
        return prompts
    }

    /// Edited "Kleiner machen" prompts; nil falls back to the bundled defaults.
    static var splitPrompts: SplitPrompts {
        get {
            guard let data = UserDefaults.standard.data(forKey: "splitPrompts"),
                  let stored = try? JSONDecoder().decode(SplitPrompts.self, from: data) else {
                return defaultSplitPrompts
            }
            return stored.normalized(over: defaultSplitPrompts)
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            UserDefaults.standard.set(data, forKey: "splitPrompts")
        }
    }

    static func resetSplitPrompts() {
        UserDefaults.standard.removeObject(forKey: "splitPrompts")
    }
}

/// Port of `web/src/rules/focusReminders.ts`.
enum FocusReminders {
    static let defaults = ["Kurz durchatmen"]
    static let max = 5

    static func normalize(_ value: [String]?) -> [String] {
        guard let value else { return defaults }
        return value
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { String($0.prefix(80)) }
            .prefix(max)
            .map { $0 }
    }
}
