import type { AppEvent, FocusSession, Habit } from '@shared/types'
import { dateKey, parseDateKey } from './dates'
import {
  dayStreak,
  habitStreak,
  isCoupleActivity,
  isFocusActivity,
  isRecoveryActivity,
} from './streaks'

/**
 * "Das habe ich schon geschafft" (Kompass). Pure functions over the event
 * log, nothing is ever stored.
 */

export type CompassHabit = Pick<Habit, 'id' | 'type' | 'weekdays' | 'targetPerWeek'>

export interface CompassStats {
  /** total minutes of completed (counted) focus sessions */
  focusMinutes: number
  /** number of completed quests */
  questsCompleted: number
  /** longest streak across learning, recovery, couple time and all habits */
  longestStreak: number
  /** days since the earliest event in the log, 0 with an empty log */
  daysSinceFirstEntry: number
}

/** Total focus minutes: joins completed-session events with their sessions. */
export function focusMinutesTotal(
  events: AppEvent[],
  focusSessions: Pick<FocusSession, 'id' | 'minutes'>[],
): number {
  const minutesById = new Map(focusSessions.map((session) => [session.id, session.minutes]))
  return events.reduce(
    (sum, event) =>
      event.type === 'focus_session_completed'
        ? sum + (minutesById.get(event.sessionId) ?? 0)
        : sum,
    0,
  )
}

/** Number of completed quests. */
export function questsCompleted(events: AppEvent[]): number {
  return events.filter((event) => event.type === 'quest_completed').length
}

/**
 * Longest streak across all sources: learning (focus sessions), recovery,
 * couple time and every habit.
 */
export function longestStreak(
  events: AppEvent[],
  habits: CompassHabit[],
  today: string,
): number {
  let longest = 0
  for (const match of [isFocusActivity, isRecoveryActivity, isCoupleActivity]) {
    longest = Math.max(longest, dayStreak(events, match, today))
  }
  for (const habit of habits) {
    longest = Math.max(longest, habitStreak({ habit, events, today }))
  }
  return longest
}

/** Days since the earliest event; an empty log means 0 (nothing yet). */
export function daysSinceFirstEntry(events: AppEvent[], today: string): number {
  if (events.length === 0) return 0
  const first = events.reduce((earliest, event) => (event.at < earliest.at ? event : earliest))
  const days = Math.round(
    (parseDateKey(today).getTime() - parseDateKey(dateKey(first.at)).getTime()) / 86_400_000,
  )
  return Math.max(0, days)
}

/** All "Das habe ich schon geschafft" numbers in one call. */
export function compassStats(
  events: AppEvent[],
  focusSessions: Pick<FocusSession, 'id' | 'minutes'>[],
  habits: CompassHabit[],
  today: string,
): CompassStats {
  return {
    focusMinutes: focusMinutesTotal(events, focusSessions),
    questsCompleted: questsCompleted(events),
    longestStreak: longestStreak(events, habits, today),
    daysSinceFirstEntry: daysSinceFirstEntry(events, today),
  }
}
