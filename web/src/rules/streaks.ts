import type { AppEvent, Habit } from '@shared/types'
import { addDays, dateKey, isoWeekId, weekday, weekStart } from './dates'
import { eventsWithActiveScheduleCompletions } from './scheduleProgress'

/**
 * Streak rules. Pure functions: free days never break a streak, a joker
 * (at most one per habit per ISO week) rescues one missed day or week,
 * and today never breaks a streak while it is still running.
 */

const MAX_LOOKBACK_DAYS = 10000

/**
 * Consecutive days with activity, counting back from `today`.
 * If today has no activity yet the streak is not broken; it counts
 * backwards from yesterday.
 */
export function dayStreak(
  events: AppEvent[],
  match: (event: AppEvent) => boolean,
  today: string,
): number {
  const activeDays = new Set(
    eventsWithActiveScheduleCompletions(events).filter(match).map((event) => dateKey(event.at)),
  )
  let streak = 0
  let day = activeDays.has(today) ? today : addDays(today, -1)
  while (activeDays.has(day)) {
    streak++
    day = addDays(day, -1)
    if (streak > MAX_LOOKBACK_DAYS) break
  }
  return streak
}

/** Activity predicate for learning streaks (any focus session counts, incl. mini). */
export function isFocusActivity(event: AppEvent): boolean {
  return event.type === 'focus_session_completed'
}

/** Activity predicate for recovery streaks. */
export function isRecoveryActivity(event: AppEvent): boolean {
  return event.type === 'schedule_block_completed' && event.category === 'recovery'
}

/** Activity predicate for couple-time streaks. */
export function isCoupleActivity(event: AppEvent): boolean {
  return event.type === 'schedule_block_completed' && event.category === 'couple'
}

export interface HabitStreakInput {
  habit: Pick<Habit, 'id' | 'type' | 'weekdays' | 'targetPerWeek'>
  events: AppEvent[]
  /** local date key of "now" */
  today: string
}

/**
 * Streak for a habit.
 * - type 'weekdays': only the configured weekdays are scheduled; free days
 *   never break the streak.
 * - type 'weeklyTarget': the streak counts consecutive full weeks that met
 *   the target; the running week is never broken while incomplete.
 * A missed scheduled day/week is redeemed by a joker used for this habit
 * in the same ISO week.
 */
export function habitStreak({ habit, events, today }: HabitStreakInput): number {
  const relevant = events.filter(
    (event) =>
      (event.type === 'habit_checked' && event.habitId === habit.id) ||
      (event.type === 'joker_used' && event.habitId === habit.id),
  )
  const checkedDays = new Set(
    relevant.filter((e) => e.type === 'habit_checked').map((e) => dateKey(e.at)),
  )
  const jokersPerWeek = new Map<string, number>()
  for (const event of relevant) {
    if (event.type === 'joker_used') {
      const week = isoWeekId(dateKey(event.at))
      jokersPerWeek.set(week, (jokersPerWeek.get(week) ?? 0) + 1)
    }
  }
  return habit.type === 'weekdays'
    ? weekdayHabitStreak(habit.weekdays, checkedDays, jokersPerWeek, today)
    : weeklyTargetHabitStreak(habit.targetPerWeek, checkedDays, jokersPerWeek, today)
}

function weekdayHabitStreak(
  scheduledWeekdays: number[],
  checkedDays: Set<string>,
  jokersPerWeek: Map<string, number>,
  today: string,
): number {
  const isScheduled = (day: string) => scheduledWeekdays.includes(weekday(day))
  const jokersLeft = new Map(jokersPerWeek)
  let streak = 0
  let day = today

  // Today never breaks the streak: an unchecked scheduled day is simply not counted yet.
  if (isScheduled(day) && checkedDays.has(day)) {
    streak++
  }
  day = addDays(day, -1)

  while (streak <= MAX_LOOKBACK_DAYS) {
    if (!isScheduled(day)) {
      day = addDays(day, -1)
      continue
    }
    if (checkedDays.has(day)) {
      streak++
    } else {
      const week = isoWeekId(day)
      const left = jokersLeft.get(week) ?? 0
      if (left > 0) {
        jokersLeft.set(week, left - 1)
      } else {
        break
      }
    }
    day = addDays(day, -1)
  }
  return streak
}

function weeklyTargetHabitStreak(
  targetPerWeek: number,
  checkedDays: Set<string>,
  jokersPerWeek: Map<string, number>,
  today: string,
): number {
  const checksPerWeek = new Map<string, number>()
  for (const day of checkedDays) {
    const week = isoWeekId(day)
    checksPerWeek.set(week, (checksPerWeek.get(week) ?? 0) + 1)
  }
  const jokersLeft = new Map(jokersPerWeek)
  let streak = 0

  // The running week is never broken while incomplete.
  if ((checksPerWeek.get(isoWeekId(today)) ?? 0) >= targetPerWeek) {
    streak++
  }

  // Walk back over full weeks, starting with the previous one.
  let day = addDays(weekStart(today), -1)
  while (streak <= MAX_LOOKBACK_DAYS) {
    const week = isoWeekId(day)
    if ((checksPerWeek.get(week) ?? 0) >= targetPerWeek) {
      streak++
    } else {
      const left = jokersLeft.get(week) ?? 0
      if (left > 0) {
        jokersLeft.set(week, left - 1)
      } else {
        break
      }
    }
    day = addDays(weekStart(day), -1)
  }
  return streak
}
