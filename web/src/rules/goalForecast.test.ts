import { describe, expect, it } from 'vitest'
import testcases from '@shared/testcases/goalForecast.testcases.json'
import { goalForecast, type ForecastGoal } from './goalForecast'

describe('weekly goal forecast (testcases from shared/testcases/goalForecast.testcases.json)', () => {
  it.each(testcases.cases)('$name', (testCase) => {
    const goals = testCase.goals as ForecastGoal[]
    expect(goalForecast(testCase.today, goals)).toEqual(testCase.expected)
  })
})
