// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from 'vitest'
import 'fake-indexeddb/auto'
import { createPinia, setActivePinia } from 'pinia'
import { useWeeklyGoalsStore } from './weeklyGoals'
import { db } from '@/db/database'

describe('weekly goals store', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('seeds the three default goals on first load', async () => {
    const store = useWeeklyGoalsStore()
    await store.load()
    expect(store.goals.map((goal) => goal.title)).toEqual(['Fokusrunden', 'Erholung', 'Zu zweit'])
    expect(store.goals.map((goal) => goal.target)).toEqual([6, 3, 2])

    // a second load does not duplicate them
    await store.load()
    expect(store.goals).toHaveLength(3)
  })

  it('adds, updates and soft-deletes goals', async () => {
    const store = useWeeklyGoalsStore()
    await store.load()

    const added = await store.add({ title: 'Quests', counter: 'questsCompleted', target: 4 })
    expect(store.goals).toHaveLength(4)
    expect(added.counter).toBe('questsCompleted')

    await store.update(added, { title: 'Quests erledigt', target: 5 })
    expect(store.goals.find((goal) => goal.id === added.id)?.target).toBe(5)
    expect(store.goals.find((goal) => goal.id === added.id)?.title).toBe('Quests erledigt')

    await store.remove(added)
    expect(store.goals).toHaveLength(3)
    expect((await db.weeklyGoals.get(added.id))?.deletedAt).not.toBeNull()
  })
})
