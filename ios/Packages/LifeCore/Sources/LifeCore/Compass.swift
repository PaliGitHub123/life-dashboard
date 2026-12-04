import Foundation

/// Pure rules for the weekly goal forecast and the compass, ported 1:1 from
/// `web/src/rules/goalForecast.ts`, `compassStats.ts` and `compassWelcome.ts`.
/// Nothing here reads or writes storage.

// MARK: - Weekly goal forecast (web: goalForecast.ts)

public enum GoalForecastRule {

    public struct Input: Equatable, Sendable {
        public var title: String
        public var target: Int
        public var done: Int

        public init(title: String, target: Int, done: Int) {
            self.title = title
            self.target = target
            self.done = done
        }
    }

    public struct Item: Equatable, Sendable {
        public var title: String
        /// the weekly target of the goal
        public var target: Int
        /// how many are still missing this week
        public var remaining: Int
        /// smallest whole number per remaining day that reaches the target
        public var perDay: Int
        /// days from today through Sunday, including today
        public var daysLeft: Int

        public init(title: String, target: Int, remaining: Int, perDay: Int, daysLeft: Int) {
            self.title = title
            self.target = target
            self.remaining = remaining
            self.perDay = perDay
            self.daysLeft = daysLeft
        }
    }

    public struct Forecast: Equatable, Sendable {
        public var items: [Item]
        public var allDone: Bool

        public init(items: [Item], allDone: Bool) {
            self.items = items
            self.allDone = allDone
        }
    }

    /// Forecast for the weekly goals: what is still open this week and how
    /// much per day reaches the target by Sunday. Pure function, no storage.
    public static func forecast(today: String, goals: [Input]) -> Forecast {
        let daysLeft = 7 - Dates.weekdayMondayOffset(today)
        let items = goals
            .map { goal -> Item in
                let remaining = max(0, goal.target - goal.done)
                let perDay = Int(ceil(Double(remaining) / Double(daysLeft)))
                return Item(title: goal.title, target: goal.target, remaining: remaining,
                            perDay: perDay, daysLeft: daysLeft)
            }
            .filter { $0.remaining > 0 }
        return Forecast(items: items, allDone: items.isEmpty)
    }
}

// MARK: - Compass stats (web: compassStats.ts)

public enum CompassStatsRule {

    public struct Stats: Equatable, Sendable {
        /// total minutes of completed (counted) focus sessions
        public var focusMinutes: Double
        /// number of completed quests
        public var questsCompleted: Int
        /// longest streak across learning, recovery, couple time and all habits
        public var longestStreak: Int
        /// days since the earliest event in the log, 0 with an empty log
        public var daysSinceFirstEntry: Int

        public init(focusMinutes: Double, questsCompleted: Int,
                    longestStreak: Int, daysSinceFirstEntry: Int) {
            self.focusMinutes = focusMinutes
            self.questsCompleted = questsCompleted
            self.longestStreak = longestStreak
            self.daysSinceFirstEntry = daysSinceFirstEntry
        }
    }

    /// Total focus minutes: joins completed-session events with their sessions.
    public static func focusMinutesTotal(events: [EventRecord], sessions: [FocusSession]) -> Double {
        let minutesById = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0.minutes) })
        return events.reduce(0.0) { sum, event in
            guard event.type == "focus_session_completed" else { return sum }
            return sum + (minutesById[event.sessionId ?? ""] ?? 0)
        }
    }

    /// Number of completed quests.
    public static func questsCompleted(events: [EventRecord]) -> Int {
        events.filter { $0.type == "quest_completed" }.count
    }

    /// Longest streak across all sources: learning (focus sessions), recovery,
    /// couple time and every habit.
    public static func longestStreak(events: [EventRecord], habits: [Habit], today: String) -> Int {
        var longest = 0
        for match in [Streaks.isFocusActivity, Streaks.isRecoveryActivity, Streaks.isCoupleActivity] {
            longest = max(longest, Streaks.dayStreak(events: events, match: match, today: today))
        }
        for habit in habits {
            let input = Streaks.HabitStreakInput(habit: habit, events: events, today: today)
            longest = max(longest, Streaks.habitStreak(input))
        }
        return longest
    }

    /// Days since the earliest event; an empty log means 0 (nothing yet).
    public static func daysSinceFirstEntry(events: [EventRecord], today: String) -> Int {
        guard let first = events.min(by: { $0.at < $1.at }) else { return 0 }
        guard let todayDate = Dates.parseDateKey(today),
              let firstDate = Dates.parseDateKey(Dates.dateKey(iso: first.at)) else { return 0 }
        let days = Int(round(todayDate.timeIntervalSince(firstDate) / 86_400))
        return max(0, days)
    }

    /// All "Das habe ich schon geschafft" numbers in one call.
    public static func stats(events: [EventRecord], sessions: [FocusSession],
                             habits: [Habit], today: String) -> Stats {
        Stats(
            focusMinutes: focusMinutesTotal(events: events, sessions: sessions),
            questsCompleted: questsCompleted(events: events),
            longestStreak: longestStreak(events: events, habits: habits, today: today),
            daysSinceFirstEntry: daysSinceFirstEntry(events: events, today: today)
        )
    }
}

// MARK: - Welcome back (web: compassWelcome.ts)

public enum CompassWelcomeRule {

    /// Minimum number of days without an event before the welcome hint shows.
    public static let welcomeBackMinDays = 3

    public struct WelcomeBackState: Equatable, Sendable {
        /// true when the last event is at least welcomeBackMinDays days back
        public var showWelcome: Bool
        /// whole days since the most recent event; 0 with an empty log
        public var daysSinceLastEvent: Int

        public init(showWelcome: Bool, daysSinceLastEvent: Int) {
            self.showWelcome = showWelcome
            self.daysSinceLastEvent = daysSinceLastEvent
        }
    }

    /// Decides whether the Today view shows the "Willkommen zurück" hint.
    /// An empty event log means the app was never used, so there is nothing
    /// to come back to and no hint shows.
    public static func welcomeBack(events: [EventRecord], today: String,
                                   minDays: Int = welcomeBackMinDays) -> WelcomeBackState {
        guard let last = events.max(by: { $0.at < $1.at }) else {
            return WelcomeBackState(showWelcome: false, daysSinceLastEvent: 0)
        }
        guard let todayDate = Dates.parseDateKey(today),
              let lastDate = Dates.parseDateKey(Dates.dateKey(iso: last.at)) else {
            return WelcomeBackState(showWelcome: false, daysSinceLastEvent: 0)
        }
        let days = max(0, Int(round(todayDate.timeIntervalSince(lastDate) / 86_400)))
        return WelcomeBackState(showWelcome: days >= minDays, daysSinceLastEvent: days)
    }

    /// Open quests that are due today or earlier — the backlog that
    /// "Alle auf später verschieben" clears by removing their due dates.
    /// Completing quests never loses XP, so postponing does not either.
    public static func questsDueUntil(quests: [Quest], today: String) -> [Quest] {
        quests.filter { quest in
            quest.completedAt == nil && quest.dueDate != nil && quest.dueDate! <= today
        }
    }
}
