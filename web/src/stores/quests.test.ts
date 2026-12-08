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

  it('deletes completed quests on the next day at 4 AM and keeps recent ones', async () => {
    const quests = useQuestsStore()
    const old = await quests.addQuest({ title: 'Gestern abgehakt', size: 'small', dueDate: null })
    const recent = await quests.addQuest({ title: 'Heute abgehakt', size: 'small', dueDate: null })
    const open = await quests.addQuest({ title: 'Noch offen', size: 'small', dueDate: null })

    const now = new Date()
    const twoDaysAgo = new Date(now)
    twoDaysAgo.setDate(twoDaysAgo.getDate() - 2)
    await quests.completeQuest(old)
    await db.quests.update(old.id, { completedAt: twoDaysAgo.toISOString() })
    await quests.completeQuest(recent)
    await quests.load()

    expect(quests.quests.some((quest) => quest.id === old.id)).toBe(false)
    expect(quests.quests.some((quest) => quest.id === recent.id)).toBe(true)
    expect(quests.quests.some((quest) => quest.id === open.id)).toBe(true)
    expect((await db.quests.get(old.id))?.deletedAt).not.toBeNull()
    // The XP event of the old quest stays in the log.
    expect(await db.events.where('type').equals('quest_completed').count()).toBe(2)
  })

  it('deletes the steps of an expired completed quest', async () => {
    const quests = useQuestsStore()
    const quest = await quests.addQuest({ title: 'Mit Schritten', size: 'medium', dueDate: null })
    await db.questSteps.add({
      id: crypto.randomUUID(),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      deletedAt: null,
      questId: quest.id,
      title: 'Erster Schritt',
      done: false,
      position: 0,
    })

    const yesterday = new Date()
    yesterday.setDate(yesterday.getDate() - 1)
    await db.quests.update(quest.id, { completedAt: yesterday.toISOString() })
    await quests.load()

    expect(quests.quests.some((item) => item.id === quest.id)).toBe(false)
    const step = await db.questSteps.where('questId').equals(quest.id).first()
    expect(step?.deletedAt).not.toBeNull()
  })

  it('prepends split steps before existing ones and logs quest_split without XP', async () => {
    const quests = useQuestsStore()
    const quest = await quests.addQuest({ title: 'Aufsatz schreiben', size: 'large', dueDate: null })
    await db.questSteps.add({
      id: crypto.randomUUID(),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      deletedAt: null,
      questId: quest.id,
      title: 'Quelle suchen',
      done: false,
      position: 0,
    })

    await quests.splitQuest(quest, 'Dokument öffnen', ['Titel schreiben', '  '])

    const steps = (await db.questSteps.where('questId').equals(quest.id).toArray())
      .filter((step) => step.deletedAt === null)
      .sort((a, b) => a.position - b.position)
    expect(steps.map((step) => step.title)).toEqual(['Dokument öffnen', 'Titel schreiben', 'Quelle suchen'])

    const splitEvent = await db.events.where('type').equals('quest_split').first()
    expect(splitEvent).toMatchObject({ questId: quest.id, steps: 2 })
    // Splitting gives no XP: no focus or quest events, only the split marker.
    expect(await db.events.where('type').equals('quest_completed').count()).toBe(0)
    expect(await db.events.where('type').equals('focus_session_completed').count()).toBe(0)
  })

  it('does not log a split without a first step', async () => {
    const quests = useQuestsStore()
    const quest = await quests.addQuest({ title: 'Aufsatz', size: 'medium', dueDate: null })

    await quests.splitQuest(quest, '   ', ['Titel schreiben'])

    expect(await db.events.where('type').equals('quest_split').count()).toBe(0)
    expect((await db.questSteps.where('questId').equals(quest.id).count())).toBe(0)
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

  it('orders categories by position and reorders them via moveCategory', async () => {
    const quests = useQuestsStore()
    await quests.addCategory('Uni')
    await quests.addCategory('Arbeit')
    await quests.addCategory('Zuhause')
    expect(quests.categories.map((category) => category.name)).toEqual(['Uni', 'Arbeit', 'Zuhause'])

    const arbeit = quests.categories.find((category) => category.name === 'Arbeit')
    if (arbeit === undefined) throw new Error('Created category was not found')
    await quests.moveCategory(arbeit.id, 0)
    expect(quests.categories.map((category) => category.name)).toEqual(['Arbeit', 'Uni', 'Zuhause'])

    const zuhause = quests.categories.find((category) => category.name === 'Zuhause')
    if (zuhause === undefined) throw new Error('Created category was not found')
    // An index beyond the end clamps to the last slot.
    await quests.moveCategory(zuhause.id, 99)
    expect(quests.categories.map((category) => category.name)).toEqual(['Arbeit', 'Uni', 'Zuhause'])

    const positions = await db.questCategories.toArray()
    expect(positions.find((category) => category.id === arbeit.id)?.position).toBe(0)
    expect(positions.find((category) => category.id === zuhause.id)?.position).toBe(2)
  })
})
