import { describe, expect, it } from 'vitest'
import type { AppEvent } from '@shared/types'
import testcases from '@shared/testcases/xp.testcases.json'
import { coinBalance, coinsFromXp, totalXp, xpForEvent } from './xp'

interface RawEvent {
  type: string
  at?: string
  [key: string]: unknown
}

function toEvent(raw: RawEvent, index: number): AppEvent {
  return {
    id: `test-${index}`,
    at: raw.at ?? '2025-12-02T12:00:00',
    ...raw,
  } as unknown as AppEvent
}

describe('xp rules (testcases from shared/testcases/xp.testcases.json)', () => {
  it.each(testcases.cases)('$name', (testCase) => {
    const events = (testCase.events as RawEvent[]).map(toEvent)
    if (testCase.expectedXp !== undefined) {
      expect(events.reduce((sum, event) => sum + xpForEvent(event), 0)).toBe(testCase.expectedXp)
      expect(totalXp(events)).toBe(testCase.expectedXp)
    }
    if (testCase.totalXp !== undefined) {
      expect(coinsFromXp(testCase.totalXp)).toBe(testCase.expectedCoins)
    }
    if (testCase.expectedCoinBalance !== undefined) {
      expect(coinBalance(events)).toBe(testCase.expectedCoinBalance)
    }
  })
})

describe('xpForEvent', () => {
  it('gives quest_split events zero XP (keeps totalXp finite)', () => {
    const event = toEvent({ type: 'quest_split', questId: 'q1', steps: 2 }, 0)
    expect(xpForEvent(event)).toBe(0)
    expect(totalXp([event, toEvent({ type: 'habit_checked' }, 1)])).not.toBeNaN()
  })
})
