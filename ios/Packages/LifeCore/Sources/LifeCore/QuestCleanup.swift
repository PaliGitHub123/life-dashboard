import Foundation

/// Rule for cleaning up completed quests: a quest that was checked off is
/// deleted on the next day at 4 AM. Pure and portable.
/// Web reference: `web/src/rules/questCleanup.ts`.

/// The most recent 4 AM boundary at or before `now`.
/// A quest completed at day D is due for cleanup once `now` has passed
/// 4 AM on day D + 1, which is exactly when its completedAt lies before
/// this boundary.
public func lastFourAmBoundary(now: Date) -> Date {
    let todayAtFour = Calendar.current.date(bySettingHour: 4, minute: 0, second: 0, of: now) ?? now
    if todayAtFour > now {
        return Calendar.current.date(byAdding: .day, value: -1, to: todayAtFour) ?? now
    }
    return todayAtFour
}

/// True when a quest completed at `completedAt` is due for cleanup.
public func isCompletedQuestExpired(completedAt: String, now: Date) -> Bool {
    guard let completed = Dates.parseIso(completedAt) else { return false }
    return completed < lastFourAmBoundary(now: now)
}
