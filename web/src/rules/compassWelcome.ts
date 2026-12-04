import type { AppEvent, Quest } from '@shared/types'
import { dateKey, parseDateKey } from './dates'

/**
 * "Willkommen zurück" (Kompass). Pure functions over the event log and the
 * quest list, nothing is ever stored. Pauses are never framed as a loss:
 * the welcome hint is friendly, offers a "Kleiner Neustart" and an optional
 * "Alle auf später verschieben" without any XP deduction or red backlog.
 */

/** Minimum number of days without an event before the welcome hint shows. */
export const WELCOME_BACK_MIN_DAYS = 3

export interface WelcomeBackState {
  /** true when the last event is at least WELCOME_BACK_MIN_DAYS days back */
  showWelcome: boolean
  /** whole days since the most recent event; 0 with an empty log */
  daysSinceLastEvent: number
}

/**
 * Decides whether the Today view shows the "Willkommen zurück" hint.
 * An empty event log means the app was never used, so there is nothing
 * to come back to and no hint shows.
 */
export function welcomeBack(
  events: AppEvent[],
  today: string,
  minDays: number = WELCOME_BACK_MIN_DAYS,
): WelcomeBackState {
  if (events.length === 0) return { showWelcome: false, daysSinceLastEvent: 0 }
  const last = events.reduce((latest, event) => (event.at > latest.at ? event : latest))
  const days = Math.round(
    (parseDateKey(today).getTime() - parseDateKey(dateKey(last.at)).getTime()) / 86_400_000,
  )
  const daysSinceLastEvent = Math.max(0, days)
  return { showWelcome: daysSinceLastEvent >= minDays, daysSinceLastEvent }
}

/**
 * Open quests that are due today or earlier — the backlog that
 * "Alle auf später verschieben" clears by removing their due dates.
 * Completing quests never loses XP, so postponing does not either.
 */
export function questsDueUntil(quests: Quest[], today: string): Quest[] {
  return quests.filter(
    (quest) => quest.completedAt === null && quest.dueDate !== null && quest.dueDate <= today,
  )
}
