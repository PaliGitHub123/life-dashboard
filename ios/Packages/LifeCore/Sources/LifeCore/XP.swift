import Foundation

/// XP rules, ported 1:1 from `web/src/rules/xp.ts`.
public enum XP {
    /// XP a single event is worth. Recovery and couple time never earn XP.
    public static func forEvent(_ event: AppEvent, config: AppConfig) -> Int {
        let xp = config.xp
        switch event.type {
        case "focus_session_completed":
            switch event.kind {
            case "mini": return xp.miniStart
            case "round15": return xp.focusRound15
            default: return xp.focusRound25
            }
        case "quest_completed":
            switch event.size {
            case "small": return xp.questSmall
            case "medium": return xp.questMedium
            default: return xp.questLarge
            }
        case "habit_checked":
            return xp.habitChecked
        default:
            // schedule_block_completed, joker_used, reward_redeemed
            return 0
        }
    }

    /// Total XP over all events (append-only log).
    public static func total(_ events: [AppEvent], config: AppConfig) -> Int {
        events.reduce(0) { $0 + forEvent($1, config: config) }
    }

    /// Coins earned per complete xpPerCoin block of XP, floored.
    public static func coinsFromXp(_ total: Int, config: AppConfig) -> Int {
        total / config.xpPerCoin
    }

    /// Coin balance: earned coins minus coins spent on redeemed rewards.
    public static func coinBalance(_ events: [AppEvent], config: AppConfig) -> Int {
        let spent = events.reduce(0) { sum, event in
            event.type == "reward_redeemed" ? sum + (event.cost ?? 0) : sum
        }
        return coinsFromXp(total(events, config: config), config: config) - spent
    }

    // Same rules for the GRDB event record.
    public static func total(_ records: [EventRecord], config: AppConfig) -> Int {
        records.reduce(0) { $0 + forEvent($1, config: config) }
    }

    public static func forEvent(_ record: EventRecord, config: AppConfig) -> Int {
        forEvent(
            AppEvent(
                type: record.type,
                kind: record.kind,
                size: record.size,
                category: record.category,
                cost: record.cost
            ),
            config: config
        )
    }

    public static func coinBalance(_ records: [EventRecord], config: AppConfig) -> Int {
        let spent = records.reduce(0) { sum, record in
            record.type == "reward_redeemed" ? sum + (record.cost ?? 0) : sum
        }
        return coinsFromXp(total(records, config: config), config: config) - spent
    }
}
