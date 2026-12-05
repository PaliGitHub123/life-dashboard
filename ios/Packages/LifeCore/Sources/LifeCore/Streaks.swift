import Foundation

/// Streak rules, ported 1:1 from `web/src/rules/streaks.ts`.
public enum Streaks {
    static let maxLookbackDays = 10000

    /// Consecutive days with activity, counting back from `today`.
    /// If today has no activity yet the streak is not broken.
    public static func dayStreak(
        events: [EventRecord],
        match: (EventRecord) -> Bool,
        today: String
    ) -> Int {
        let activeDays = Set(
            ScheduleProgress.eventsWithActiveCompletions(events)
                .filter(match)
                .map { Dates.dateKey(iso: $0.at) }
        )
        var streak = 0
        var day = activeDays.contains(today) ? today : Dates.addDays(today, -1)
        while activeDays.contains(day) {
            streak += 1
            day = Dates.addDays(day, -1)
            if streak > maxLookbackDays { break }
        }
        return streak
    }

    /// Learning streaks: any focus session counts, incl. mini.
    public static func isFocusActivity(_ event: EventRecord) -> Bool {
        event.type == "focus_session_completed"
    }

    public static func isRecoveryActivity(_ event: EventRecord) -> Bool {
        event.type == "schedule_block_completed" && event.category == "recovery"
    }

    public static func isCoupleActivity(_ event: EventRecord) -> Bool {
        event.type == "schedule_block_completed" && event.category == "couple"
    }

    public struct HabitStreakInput: Sendable {
        public var habitId: String
        public var type: HabitType
        public var weekdays: [Int]
        public var targetPerWeek: Int
        public var events: [EventRecord]
        public var today: String

        public init(habit: Habit, events: [EventRecord], today: String) {
            self.habitId = habit.id
            self.type = habit.type
            self.weekdays = habit.weekdays
            self.targetPerWeek = habit.targetPerWeek
            self.events = events
            self.today = today
        }
    }

    /// Streak for a habit. Free days never break the streak; a joker
    /// (at most one per habit per ISO week) rescues one missed day or week;
    /// the running day/week never breaks the streak while incomplete.
    public static func habitStreak(_ input: HabitStreakInput) -> Int {
        let relevant = input.events.filter { event in
            (event.type == "habit_checked" && event.habitId == input.habitId) ||
            (event.type == "joker_used" && event.habitId == input.habitId)
        }
        var checkedDays: Set<String> = []
        var jokersPerWeek: [String: Int] = [:]
        for event in relevant {
            if event.type == "habit_checked" {
                checkedDays.insert(Dates.dateKey(iso: event.at))
            } else {
                let week = Dates.isoWeekId(Dates.dateKey(iso: event.at))
                jokersPerWeek[week, default: 0] += 1
            }
        }
        switch input.type {
        case .weekdays:
            return weekdayHabitStreak(input.weekdays, checkedDays: checkedDays, jokersPerWeek: jokersPerWeek, today: input.today)
        case .weeklyTarget:
            return weeklyTargetHabitStreak(input.targetPerWeek, checkedDays: checkedDays, jokersPerWeek: jokersPerWeek, today: input.today)
        }
    }

    static func weekdayHabitStreak(
        _ scheduledWeekdays: [Int],
        checkedDays: Set<String>,
        jokersPerWeek: [String: Int],
        today: String
    ) -> Int {
        func isScheduled(_ day: String) -> Bool {
            scheduledWeekdays.contains(Dates.weekday(day))
        }
        var jokersLeft = jokersPerWeek
        var streak = 0
        var day = today

        // Today never breaks the streak.
        if isScheduled(day) && checkedDays.contains(day) {
            streak += 1
        }
        day = Dates.addDays(day, -1)

        while streak <= maxLookbackDays {
            if !isScheduled(day) {
                day = Dates.addDays(day, -1)
                continue
            }
            if checkedDays.contains(day) {
                streak += 1
            } else {
                let week = Dates.isoWeekId(day)
                let left = jokersLeft[week] ?? 0
                if left > 0 {
                    jokersLeft[week] = left - 1
                } else {
                    break
                }
            }
            day = Dates.addDays(day, -1)
        }
        return streak
    }

    static func weeklyTargetHabitStreak(
        _ targetPerWeek: Int,
        checkedDays: Set<String>,
        jokersPerWeek: [String: Int],
        today: String
    ) -> Int {
        var checksPerWeek: [String: Int] = [:]
        for day in checkedDays {
            checksPerWeek[Dates.isoWeekId(day), default: 0] += 1
        }
        var jokersLeft = jokersPerWeek
        var streak = 0

        // The running week is never broken while incomplete.
        if (checksPerWeek[Dates.isoWeekId(today)] ?? 0) >= targetPerWeek {
            streak += 1
        }

        var day = Dates.addDays(Dates.weekStart(today), -1)
        while streak <= maxLookbackDays {
            let week = Dates.isoWeekId(day)
            if (checksPerWeek[week] ?? 0) >= targetPerWeek {
                streak += 1
            } else {
                let left = jokersLeft[week] ?? 0
                if left > 0 {
                    jokersLeft[week] = left - 1
                } else {
                    break
                }
            }
            day = Dates.addDays(Dates.weekStart(day), -1)
        }
        return streak
    }
}
