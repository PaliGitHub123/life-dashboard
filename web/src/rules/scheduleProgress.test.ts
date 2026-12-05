import { describe, expect, it } from 'vitest'
import type { AppEvent, ScheduleCategory } from '@shared/types'
import fixtures from '@shared/testcases/scheduleProgress.testcases.json'
import { countScheduleCompletions } from './scheduleProgress'

describe('schedule completion progress', () => {
  it.each(fixtures.cases)('$name', (testCase) => {
    expect(
      countScheduleCompletions(
        testCase.events as AppEvent[],
        testCase.category as ScheduleCategory,
        testCase.from,
        testCase.to,
      ),
    ).toBe(testCase.expected)
  })
})
