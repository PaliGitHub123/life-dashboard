import type { AppEvent, ScheduleBlock, WeeklyGoal } from '@shared/types'
import { dateKey, weekStart } from './dates'
import { activeScheduleCompletions } from './scheduleProgress'

/**
 * How a weekly goal progresses. Pure and portable (no Vue/Dexie).
 *
 * - Checkable goals are ticked off by hand; the tick state lives in a
 *   settings entry keyed `${goalId}|${weekStart}`.
 * - focusRounds counts focus sessions, questsCompleted counts completed
 *   to-dos — both unchanged from the event log.
 * - All other goals count completed schedule blocks: blocks linked to the
 *   goal (any category) plus, for recovery/couple goals, unlinked blocks
 *   of the matching category. Blocks linked to a different goal never count.
 */

export type WeeklyGoalChecks = Record<string, number>

export function checksKey(goalId: string, weekStart: string): string {
  return `${goalId}|${weekStart}`
}

/** The category an unlinked block must have to count for the counter. */
const COUNTER_CATEGORY: Partial<Record<WeeklyGoal['counter'], ScheduleBlock['category']>> = {
  recoveryBlocks: 'recovery',
  coupleBlocks: 'couple',
}

export function weeklyGoalDone(
  goal: Pick<WeeklyGoal, 'id' | 'counter' | 'checkable'>,
  input: {
    events: AppEvent[]
    blocks: ScheduleBlock[]
    checks: WeeklyGoalChecks
    first: string
    last: string
  },
): number {
  const { events, blocks, checks, first, last } = input
  if (goal.checkable === true) {
    return checks[checksKey(goal.id, weekStart(first))] ?? 0
  }
  if (goal.counter === 'focusRounds') {
    return events.filter((event) => {
      const day = dateKey(event.at)
      return (
        day >= first &&
        day <= last &&
        event.type === 'focus_session_completed' &&
        (event.kind === 'round15' || event.kind === 'round25')
      )
    }).length
  }

  const goalIdByBlock = new Map(blocks.map((block) => [block.id, block.goalId ?? null]))
  const counterCategory = COUNTER_CATEGORY[goal.counter]

  let done = 0
  if (goal.counter === 'questsCompleted') {
    done += events.filter(
      (event) => event.type === 'quest_completed' && dateKey(event.at) >= first && dateKey(event.at) <= last,
    ).length
  }
  for (const completion of activeScheduleCompletions(events)) {
    const day = dateKey(completion.at)
    if (day < first || day > last) continue
    const linkedTo = goalIdByBlock.get(completion.blockId) ?? null
    if (linkedTo === goal.id) done += 1
    else if (linkedTo === null && counterCategory !== undefined && completion.category === counterCategory) done += 1
  }
  return done
}
