import type { AppEvent, ScheduleCategory } from '@shared/types'
import { dateKey } from './dates'

type ScheduleStateEvent = Extract<
  AppEvent,
  { type: 'schedule_block_completed' | 'schedule_block_uncompleted' }
>

function isScheduleStateEvent(event: AppEvent): event is ScheduleStateEvent {
  return event.type === 'schedule_block_completed' || event.type === 'schedule_block_uncompleted'
}

function isLegacyScheduleCompletion(
  event: AppEvent,
): event is Extract<AppEvent, { type: 'schedule_block_completed' }> {
  return event.type === 'schedule_block_completed' && !event.blockId
}

function latestScheduleStates(events: AppEvent[]): ScheduleStateEvent[] {
  const latestByBlock = new Map<string, ScheduleStateEvent>()
  for (const event of events) {
    if (!isScheduleStateEvent(event)) continue
    if (!event.blockId) continue
    const previous = latestByBlock.get(event.blockId)
    if (
      previous === undefined ||
      event.at > previous.at ||
      (event.at === previous.at && event.id > previous.id)
    ) {
      latestByBlock.set(event.blockId, event)
    }
  }
  return [...latestByBlock.values()]
}

/** Returns the current completed state for each block, preserving legacy events without block IDs. */
export function activeScheduleCompletions(events: AppEvent[]): ScheduleStateEvent[] {
  const legacyCompletions = events.filter(isLegacyScheduleCompletion)
  return [
    ...legacyCompletions,
    ...latestScheduleStates(events).filter((event) => event.type === 'schedule_block_completed'),
  ]
}

export function countScheduleCompletions(
  events: AppEvent[],
  category: ScheduleCategory,
  from: string,
  to: string,
): number {
  return activeScheduleCompletions(events).filter(
    (event) =>
      event.category === category &&
      dateKey(event.at) >= from &&
      dateKey(event.at) <= to,
  ).length
}

/** Projects the append-only schedule log to its active events for streak calculations. */
export function eventsWithActiveScheduleCompletions(events: AppEvent[]): AppEvent[] {
  const unrelatedEvents = events.filter((event) => !isScheduleStateEvent(event))
  const legacyCompletions = events.filter(isLegacyScheduleCompletion)
  return [...unrelatedEvents, ...legacyCompletions, ...latestScheduleStates(events).filter(
    (event) => event.type === 'schedule_block_completed',
  )]
}
