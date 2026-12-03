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

  it('creates categories, moves quests between them, and keeps quests when deleting a category', async () => {
    const quests = useQuestsStore()
    const first = await quests.addCategory('Uni')
    const second = await quests.addCategory('Arbeit')
    const duplicate = await quests.addCategory('uni')
    expect(first).toBe(true)
    expect(second).toBe(true)
    expect(duplicate).toBe(false)

    const category = quests.categories.find((item) => item.name === 'Uni')
    if (category === undefined) throw new Error('Created category was not found')
    const quest = await quests.addQuest({
      title: 'Lernaufgabe',
      size: 'medium',
      dueDate: null,
      categoryId: category.id,
    })
    await quests.moveQuest(quest, null)
    expect(quests.quests.find((item) => item.id === quest.id)?.categoryId).toBeNull()

    const otherQuest = await quests.addQuest({
      title: 'Noch lernen',
      size: 'small',
      dueDate: null,
      categoryId: category.id,
    })
    await quests.deleteCategory(category)
    expect(quests.quests.find((item) => item.id === otherQuest.id)?.categoryId).toBeNull()
    expect(quests.categories.some((item) => item.id === category.id)).toBe(false)
  })
})
