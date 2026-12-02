import { describe, expect, it } from 'vitest'
import type { AppEvent, Habit } from '@shared/types'
import testcases from '@shared/testcases/streaks.testcases.json'
import {
  dayStreak,
  habitStreak,
  isCoupleActivity,
  isFocusActivity,
  isRecoveryActivity,
} from './streaks'

interface RawEvent {
  type: string
  at: string
  [key: string]: unknown
}

function toEvent(raw: RawEvent, index: number): AppEvent {
  return { id: `test-${index}`, ...raw } as unknown as AppEvent
}

describe('streak rules (testcases from shared/testcases/streaks.testcases.json)', () => {
  it.each(testcases.cases)('$name', (testCase) => {
    const events = (testCase.events as RawEvent[]).map(toEvent)
    if (testCase.habit) {
      const habit = testCase.habit as unknown as Pick<
        Habit,
        'id' | 'type' | 'weekdays' | 'targetPerWeek'
      >
      expect(habitStreak({ habit, events, today: testCase.today })).toBe(testCase.expected)
    } else {
      const match = (event: AppEvent): boolean =>
        isFocusActivity(event) || isRecoveryActivity(event) || isCoupleActivity(event)
      expect(dayStreak(events, match, testCase.today)).toBe(testCase.expected)
    }
  })
})
