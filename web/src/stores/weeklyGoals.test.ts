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

  it('seeds the default goal on first load', async () => {
    const store = useWeeklyGoalsStore()
    await store.load()
    expect(store.goals.map((goal) => goal.title)).toEqual(['Fokusrunden'])
    expect(store.goals.map((goal) => goal.target)).toEqual([6])

    // a second load does not duplicate it
    await store.load()
    expect(store.goals).toHaveLength(1)
  })

  it('adds, updates and soft-deletes goals', async () => {
    const store = useWeeklyGoalsStore()
    await store.load()

    const added = await store.add({ title: 'Quests', counter: 'questsCompleted', target: 4 })
    expect(store.goals).toHaveLength(2)
    expect(added.counter).toBe('questsCompleted')

    await store.update(added, { title: 'Quests erledigt', target: 5 })
    expect(store.goals.find((goal) => goal.id === added.id)?.target).toBe(5)
    expect(store.goals.find((goal) => goal.id === added.id)?.title).toBe('Quests erledigt')

    await store.remove(added)
    expect(store.goals).toHaveLength(1)
    expect((await db.weeklyGoals.get(added.id))?.deletedAt).not.toBeNull()
  })

  it('removes the former Erholung default on load', async () => {
    const store = useWeeklyGoalsStore()
    await store.load()
    // add() reloads, so the default cleanup applies immediately
    await store.add({ title: 'Erholung', counter: 'recoveryBlocks', target: 3 })
    expect(store.goals.map((goal) => goal.title)).toEqual(['Fokusrunden'])
  })
})
