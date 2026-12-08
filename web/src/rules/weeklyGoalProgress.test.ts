import { describe, expect, it } from 'vitest'
import type { AppEvent, ScheduleBlock, WeeklyGoal } from '@shared/types'
import { checksKey, weeklyGoalDone } from './weeklyGoalProgress'

const WEEK = { first: '2026-01-05', last: '2026-01-11' } // Mon..Sun

function block(id: string, props: Partial<ScheduleBlock> = {}): ScheduleBlock {
  return {
    id,
    createdAt: '2026-01-05T08:00:00Z',
    updatedAt: '2026-01-05T08:00:00Z',
    deletedAt: null,
    date: '2026-01-06',
    start: '10:00',
    end: '11:00',
    category: 'study',
    title: null,
    tentative: false,
    done: false,
    repeat: 'none',
    repeatOf: null,
    color: null,
    ...props,
  }
}

function completion(blockId: string, category: ScheduleBlock['category'], day = '2026-01-06'): AppEvent {
  return { id: `e-${blockId}`, at: `${day}T12:00:00Z`, type: 'schedule_block_completed', blockId, category }
}

function goal(props: Partial<WeeklyGoal>): WeeklyGoal {
  return {
    id: 'g1',
    createdAt: '2026-01-05T08:00:00Z',
    updatedAt: '2026-01-05T08:00:00Z',
    deletedAt: null,
    title: 'Ziel',
    counter: 'linkedBlocks',
    target: 3,
    position: 0,
    ...props,
  }
}

const NO_CHECKS = {}

describe('weeklyGoalDone', () => {
  it('counts completed blocks linked to the goal, whatever their category', () => {
    const blocks = [block('b1', { goalId: 'g1' }), block('b2', { goalId: 'g1', category: 'recovery' }), block('b3')]
    const events = [completion('b1', 'study'), completion('b2', 'recovery'), completion('b3', 'study')]
    expect(weeklyGoalDone(goal({}), { events, blocks, checks: NO_CHECKS, ...WEEK })).toBe(2)
  })

  it('does not count blocks linked to another goal', () => {
    const blocks = [block('b1', { goalId: 'g2' })]
    const events = [completion('b1', 'study')]
    expect(weeklyGoalDone(goal({}), { events, blocks, checks: NO_CHECKS, ...WEEK })).toBe(0)
  })

  it('counts unlinked blocks of the counter category for recovery/couple goals', () => {
    const blocks = [block('b1'), block('b2', { category: 'recovery' }), block('b3', { goalId: 'g1' }), block('b4')]
    const events = [
      completion('b1', 'recovery'),
      completion('b2', 'recovery'),
      completion('b3', 'recovery'),
      completion('b4', 'recovery', '2026-01-13'), // next week, out of range
    ]
    expect(
      weeklyGoalDone(goal({ counter: 'recoveryBlocks' }), { events, blocks, checks: NO_CHECKS, ...WEEK }),
    ).toBe(3)
  })

  it('uncompleting a block removes it from the count again', () => {
    const blocks = [block('b1', { goalId: 'g1' })]
    const events: AppEvent[] = [
      completion('b1', 'study'),
      { id: 'e2', at: '2026-01-06T13:00:00Z', type: 'schedule_block_uncompleted', blockId: 'b1', category: 'study' },
    ]
    expect(weeklyGoalDone(goal({}), { events, blocks, checks: NO_CHECKS, ...WEEK })).toBe(0)
  })

  it('counts completed to-dos for questsCompleted goals, plus linked blocks', () => {
    const events: AppEvent[] = [
      { id: 'q1', at: '2026-01-06T12:00:00Z', type: 'quest_completed', questId: 'q1', size: 'medium' },
      completion('b1', 'study'),
    ]
    const blocks = [block('b1', { goalId: 'g1' })]
    expect(
      weeklyGoalDone(goal({ counter: 'questsCompleted' }), { events, blocks, checks: NO_CHECKS, ...WEEK }),
    ).toBe(2)
  })

  it('counts focus rounds only for focusRounds goals', () => {
    const events: AppEvent[] = [
      { id: 'f1', at: '2026-01-06T12:00:00Z', type: 'focus_session_completed', sessionId: 'f1', kind: 'round25' },
      completion('b1', 'study'),
    ]
    const blocks = [block('b1', { goalId: 'g1' })]
    expect(
      weeklyGoalDone(goal({ counter: 'focusRounds' }), { events, blocks, checks: NO_CHECKS, ...WEEK }),
    ).toBe(1)
  })

  it('checkable goals count manual ticks per week, not events', () => {
    const events = [completion('b1', 'study')]
    const blocks = [block('b1', { goalId: 'g1' })]
    const checks = { [checksKey('g1', '2026-01-05')]: 2 }
    expect(
      weeklyGoalDone(goal({ checkable: true }), { events, blocks, checks, ...WEEK }),
    ).toBe(2)
    expect(
      weeklyGoalDone(goal({ checkable: true }), {
        events,
        blocks,
        checks: { [checksKey('g1', '2026-01-12')]: 2 },
        ...WEEK,
      }),
    ).toBe(0)
  })
})
