import { describe, expect, it } from 'vitest'
import type { AppEvent, FocusSession, Habit } from '@shared/types'
import testcases from '@shared/testcases/compassStats.testcases.json'
import { compassStats } from './compassStats'

interface RawEvent {
  type: string
  at: string
  [key: string]: unknown
}

function toEvent(raw: RawEvent, index: number): AppEvent {
  return { id: `test-${index}`, ...raw } as unknown as AppEvent
}

describe('compass stats (testcases from shared/testcases/compassStats.testcases.json)', () => {
  it.each(testcases.cases)('$name', (testCase) => {
    const events = ((testCase.events ?? []) as RawEvent[]).map(toEvent)
    const focusSessions = (testCase.focusSessions ?? []) as unknown as Pick<
      FocusSession,
      'id' | 'minutes'
    >[]
    const habits = (testCase.habits ?? []) as unknown as Pick<
      Habit,
      'id' | 'type' | 'weekdays' | 'targetPerWeek'
    >[]
    expect(compassStats(events, focusSessions, habits, testCase.today)).toEqual(testCase.expected)
  })
})
