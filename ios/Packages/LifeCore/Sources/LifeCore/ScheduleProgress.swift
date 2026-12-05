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
}
