// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from 'vitest'
import 'fake-indexeddb/auto'
import { createPinia, setActivePinia } from 'pinia'
import { db } from '@/db/database'
import { useQuestsStore } from './quests'

describe('quests store', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('updates a quest and reopens it without awarding XP a second time', async () => {
    const quests = useQuestsStore()
    const quest = await quests.addQuest({
      title: 'Alte Aufgabe',
      size: 'small',
      dueDate: null,
    })

    await quests.completeQuest(quest)
    await quests.reopenQuest(quest)
    const reopened = quests.quests.find((item) => item.id === quest.id)
    expect(reopened?.completedAt).toBeNull()
    if (reopened === undefined) throw new Error('Reopened quest was not found')

    await quests.updateQuest(reopened, {
      title: 'Überarbeitete Aufgabe',
      size: 'large',
      dueDate: '2026-12-10',
    })
    const updated = quests.quests.find((item) => item.id === quest.id)
    if (updated === undefined) throw new Error('Updated quest was not found')
    expect(updated).toMatchObject({
      title: 'Überarbeitete Aufgabe',
      size: 'large',
      dueDate: '2026-12-10',
      completedAt: null,
    })

    await quests.completeQuest(updated)
    expect(await db.events.where('type').equals('quest_completed').count()).toBe(1)
  })
})
