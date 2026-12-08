import Foundation

/// Projects the append-only schedule log to each block's latest completion state.
public enum ScheduleProgress {
    public static func activeCompletions(_ events: [EventRecord]) -> [EventRecord] {
        var latestByBlock: [String: EventRecord] = [:]
        var legacyCompletions: [EventRecord] = []

        for event in events {
            guard event.type == "schedule_block_completed"
                    || event.type == "schedule_block_uncompleted" else { continue }
            guard let blockId = event.blockId, !blockId.isEmpty else {
                if event.type == "schedule_block_completed" { legacyCompletions.append(event) }
                continue
            }
            if let previous = latestByBlock[blockId],
               previous.at > event.at || (previous.at == event.at && previous.id >= event.id) {
                continue
            }
            latestByBlock[blockId] = event
        }

        return legacyCompletions + latestByBlock.values.filter { $0.type == "schedule_block_completed" }
    }

    public static func count(
        events: [EventRecord],
        category: String,
        from: String,
        to: String
    ) -> Int {
        activeCompletions(events).filter { event in
            guard event.category == category else { return false }
            let day = Dates.dateKey(iso: event.at)
            return day >= from && day <= to
        }.count
    }

    public static func eventsWithActiveCompletions(_ events: [EventRecord]) -> [EventRecord] {
        let unrelated = events.filter {
            $0.type != "schedule_block_completed" && $0.type != "schedule_block_uncompleted"
        }
        return unrelated + activeCompletions(events)
    }

    /// The category an unlinked block must have to count for the counter.
    /// nil = the counter never counts unlinked blocks.
    static func counterCategory(_ counter: WeeklyGoalCounter) -> ScheduleCategory? {
        switch counter {
        case .recoveryBlocks: return .recovery
        case .coupleBlocks: return .couple
        case .focusRounds, .questsCompleted, .linkedBlocks: return nil
        }
    }

    /// Weekly goal progress (web: rules/weeklyGoalProgress.ts).
    ///
    /// - Checkable goals (and "linkedBlocks" goals) count completed blocks
    ///   linked to the goal, whatever their category — the check happens on
    ///   the event itself, like recovery events.
    /// - focusRounds counts focus sessions, questsCompleted completed to-dos.
    /// - recovery/couple goals additionally count unlinked completed blocks
    ///   of their category. Blocks linked to another goal never count.
    public static func weeklyGoalDone(
        goal: WeeklyGoal,
        events: [EventRecord],
        blocks: [ScheduleBlock],
        from: String,
        to: String
    ) -> Int {
        func inWeek(_ event: EventRecord) -> Bool {
            let day = Dates.dateKey(iso: event.at)
            return day >= from && day <= to
        }

        let goalIdByBlock = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, $0.goalId) })

        if goal.checkable == true || goal.counter == .linkedBlocks {
            return activeCompletions(events).filter { completion in
                inWeek(completion) && (completion.blockId.flatMap { goalIdByBlock[$0] } ?? nil) == goal.id
            }.count
        }

        switch goal.counter {
        case .focusRounds:
            return events.filter { event in
                inWeek(event) && event.type == "focus_session_completed"
                    && (event.kind == "round15" || event.kind == "round25")
            }.count
        case .questsCompleted:
            return events.filter { inWeek($0) && $0.type == "quest_completed" }.count
        case .recoveryBlocks, .coupleBlocks:
            let category = counterCategory(goal.counter)
            var done = 0
            for completion in activeCompletions(events) where inWeek(completion) {
                let linkedTo = completion.blockId.flatMap { goalIdByBlock[$0] } ?? nil
                if linkedTo == goal.id {
                    done += 1
                } else if linkedTo == nil, let category, completion.category == category.rawValue {
                    done += 1
                }
            }
            return done
        case .linkedBlocks:
            return 0
        }
    }
}
