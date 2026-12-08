import type { AppEvent, ScheduleBlock, WeeklyGoal } from '@shared/types'
import { dateKey } from './dates'
import { activeScheduleCompletions } from './scheduleProgress'

/**
 * How a weekly goal progresses. Pure and portable (no Vue/Dexie).
 *
 * - Checkable goals (and "linkedBlocks" goals) count completed schedule
 *   blocks linked to the goal, whatever their category — the check happens
 *   on the event itself, like recovery events.
 * - focusRounds counts focus sessions, questsCompleted counts completed
 *   to-dos — both from the event log.
 * - recovery/couple goals additionally count unlinked completed blocks of
 *   their category. Blocks linked to a different goal never count.
 */

export function weeklyGoalDone(
  goal: Pick<WeeklyGoal, 'id' | 'counter' | 'checkable'>,
  input: {
    events: AppEvent[]
    blocks: ScheduleBlock[]
    first: string
    last: string
  },
): number {
  const { events, blocks, first, last } = input
  if (goal.checkable === true || goal.counter === 'linkedBlocks') {
    const goalIdByBlock = new Map(blocks.map((block) => [block.id, block.goalId ?? null]))
    return activeScheduleCompletions(events).filter((completion) => {
      const day = dateKey(completion.at)
      return (
        day >= first &&
        day <= last &&
        (goalIdByBlock.get(completion.blockId) ?? null) === goal.id
      )
    }).length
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
  const counterCategory =
    goal.counter === 'recoveryBlocks' ? 'recovery' : goal.counter === 'coupleBlocks' ? 'couple' : null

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
    else if (linkedTo === null && counterCategory !== null && completion.category === counterCategory) done += 1
  }
  return done
}
