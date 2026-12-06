/**
 * Rule for cleaning up completed quests: a quest that was checked off is
 * deleted on the next day at 4 AM. Pure and portable (no Vue/Dexie).
 */

/**
 * The most recent 4 AM boundary at or before `now`.
 * A quest completed at day D is due for cleanup once `now` has passed
 * 4 AM on day D + 1, which is exactly when its completedAt lies before
 * this boundary.
 */
export function lastFourAmBoundary(now: Date): Date {
  const boundary = new Date(now)
  boundary.setHours(4, 0, 0, 0)
  if (boundary.getTime() > now.getTime()) {
    boundary.setDate(boundary.getDate() - 1)
  }
  return boundary
}

/** True when a quest completed at `completedAt` is due for cleanup. */
export function isCompletedQuestExpired(completedAt: string, now: Date): boolean {
  return new Date(completedAt).getTime() < lastFourAmBoundary(now).getTime()
}
