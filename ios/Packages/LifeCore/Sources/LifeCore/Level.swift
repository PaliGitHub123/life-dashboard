import Foundation

/// Level rules, ported 1:1 from `web/src/rules/level.ts`.
public enum Level {
    public struct Info: Equatable, Sendable {
        public var level: Int
        /// XP already earned within the current level
        public var xpIntoLevel: Int
        /// XP needed to advance from the current level to the next
        public var xpForNextLevel: Int
        /// XP needed in total to reach the next level
        public var xpTotalForNextLevel: Int
    }

    /// Total XP needed to reach level n: base * n * (n + 1) / 2 (cumulative).
    public static func totalXpForLevel(_ level: Int, config: AppConfig) -> Int {
        config.levelBase * level * (level + 1) / 2
    }

    /// Level for a total XP amount; level 0 below the first threshold.
    public static func fromXp(_ xp: Int, config: AppConfig) -> Int {
        var level = 0
        while totalXpForLevel(level + 1, config: config) <= xp {
            level += 1
        }
        return level
    }

    public static func info(xp: Int, config: AppConfig) -> Info {
        let level = fromXp(xp, config: config)
        let currentThreshold = totalXpForLevel(level, config: config)
        let nextThreshold = totalXpForLevel(level + 1, config: config)
        return Info(
            level: level,
            xpIntoLevel: xp - currentThreshold,
            xpForNextLevel: nextThreshold - currentThreshold,
            xpTotalForNextLevel: nextThreshold
        )
    }
}
