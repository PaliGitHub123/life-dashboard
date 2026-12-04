import { describe, expect, it } from 'vitest'
import type { AppEvent, Quest } from '@shared/types'
import testcases from '@shared/testcases/compassWelcome.testcases.json'
import { welcomeBack, questsDueUntil } from './compassWelcome'

interface RawEvent {
  type: string
  at: string
  [key: string]: unknown
}

interface RawQuest {
  id: string
  title: string
  size: string
  dueDate: string | null
  completedAt: string | null
}

function toEvent(raw: RawEvent, index: number): AppEvent {
  return { id: `test-${index}`, ...raw } as unknown as AppEvent
}

function toQuest(raw: RawQuest): Quest {
  return raw as unknown as Quest
}

describe('welcome back (testcases from shared/testcases/compassWelcome.testcases.json)', () => {
  it.each(testcases.cases)('$name', (testCase) => {
    const events = ((testCase.events ?? []) as RawEvent[]).map(toEvent)
    expect(welcomeBack(events, testCase.today)).toEqual(testCase.expected)
  })
})

describe('quests due until today (testcases from shared/testcases/compassWelcome.testcases.json)', () => {
  it.each(testcases.questCases)('$name', (testCase) => {
    const quests = (testCase.quests ?? []).map(toQuest)
    expect(questsDueUntil(quests, testCase.today).map((quest) => quest.id)).toEqual(testCase.expected)
  })
})
