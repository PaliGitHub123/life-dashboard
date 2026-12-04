import Foundation

/// Configuration values. The numbers live in `shared/config/defaults.json`,
/// never in code — the app and the tests load them from there.
public struct AppConfig: Codable, Equatable, Sendable {
    public struct XPValues: Codable, Equatable, Sendable {
        public var miniStart: Int
        public var focusRound15: Int
        public var focusRound25: Int
        public var questSmall: Int
        public var questMedium: Int
        public var questLarge: Int
        public var habitChecked: Int

        public init(miniStart: Int, focusRound15: Int, focusRound25: Int,
                    questSmall: Int, questMedium: Int, questLarge: Int, habitChecked: Int) {
            self.miniStart = miniStart
            self.focusRound15 = focusRound15
            self.focusRound25 = focusRound25
            self.questSmall = questSmall
            self.questMedium = questMedium
            self.questLarge = questLarge
            self.habitChecked = habitChecked
        }
    }

    public struct WeeklyGoals: Codable, Equatable, Sendable {
        public var focusRounds: Int
        public var recoveryBlocks: Int
        /// Removed from `defaults.json` with schema v3 (weekly goals became
        /// editable entities); older files still carry it.
        public var coupleBlocks: Int

        public init(focusRounds: Int, recoveryBlocks: Int, coupleBlocks: Int = 2) {
            self.focusRounds = focusRounds
            self.recoveryBlocks = recoveryBlocks
            self.coupleBlocks = coupleBlocks
        }

        private enum CodingKeys: String, CodingKey {
            case focusRounds, recoveryBlocks, coupleBlocks
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            focusRounds = try container.decode(Int.self, forKey: .focusRounds)
            recoveryBlocks = try container.decode(Int.self, forKey: .recoveryBlocks)
            coupleBlocks = try container.decodeIfPresent(Int.self, forKey: .coupleBlocks) ?? 2
        }
    }

    public struct FocusMode: Codable, Equatable, Sendable {
        public var focus: Int
        public var `break`: Int

        public init(focus: Int, break: Int) {
            self.focus = focus
            self.break = `break`
        }
    }

    public struct FocusConfig: Codable, Equatable, Sendable {
        public var defaultMode: String
        public var modes: [String: FocusMode]
        public var miniStartMinutes: Int

        public init(defaultMode: String, modes: [String: FocusMode], miniStartMinutes: Int) {
            self.defaultMode = defaultMode
            self.modes = modes
            self.miniStartMinutes = miniStartMinutes
        }
    }

    public var xp: XPValues
    public var xpPerCoin: Int
    public var levelBase: Int
    public var weeklyGoals: WeeklyGoals
    public var focus: FocusConfig

    public init(xp: XPValues, xpPerCoin: Int, levelBase: Int,
                weeklyGoals: WeeklyGoals, focus: FocusConfig) {
        self.xp = xp
        self.xpPerCoin = xpPerCoin
        self.levelBase = levelBase
        self.weeklyGoals = weeklyGoals
        self.focus = focus
    }

    public static func load(from url: URL) throws -> AppConfig {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(AppConfig.self, from: data)
    }
}
