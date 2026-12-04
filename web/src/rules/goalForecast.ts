import type { WeeklyGoalCounter } from '@shared/types'
import { parseDateKey } from './dates'

/** A goal with its progress so far this week; the caller derives `done` from the event log. */
export interface ForecastGoal {
  title: string
  counter: WeeklyGoalCounter
  target: number
  done: number
}

/** One still-open goal and the pace needed to reach it by Sunday. */
export interface ForecastItem {
  title: string
  /** the weekly target of the goal */
  target: number
  /** how many are still missing this week */
  remaining: number
  /** smallest whole number per remaining day that reaches the target */
  perDay: number
  /** days from today through Sunday, including today */
  daysLeft: number
}

export interface GoalForecast {
  items: ForecastItem[]
  allDone: boolean
}

/**
 * Forecast for the weekly goals: what is still open this week and how much
 * per day reaches the target by Sunday. Pure function, no storage.
 */
export function goalForecast(today: string, goals: ForecastGoal[]): GoalForecast {
  const daysIntoWeek = (parseDateKey(today).getDay() + 6) % 7
  const daysLeft = 7 - daysIntoWeek
  const items = goals
    .map((goal) => {
      const remaining = Math.max(0, goal.target - goal.done)
      return {
        title: goal.title,
        target: goal.target,
        remaining,
        perDay: Math.ceil(remaining / daysLeft),
        daysLeft,
      }
    })
    .filter((item) => item.remaining > 0)
  return { items, allDone: items.length === 0 }
}
