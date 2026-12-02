import { describe, expect, it, beforeEach } from 'vitest'
import 'fake-indexeddb/auto'
import { createPinia, setActivePinia } from 'pinia'
import { useHabitsStore } from './habits'
import { db } from '@/db/database'

describe('habits store (fake-indexeddb)', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('adds a weekday habit and shows it in the list', async () => {
    const habits = useHabitsStore()
    await habits.load()
    await habits.addHabit({ name: 'Bewegung', type: 'weekdays', weekdays: [1, 3, 5], targetPerWeek: 0 })
    expect(habits.habits).toHaveLength(1)
    expect(habits.habits[0].type).toBe('weekdays')
    expect(habits.habits[0].weekdays).toEqual([1, 3, 5])
  })

  it('adds a weekly target habit', async () => {
    const habits = useHabitsStore()
    await habits.load()
    await habits.addHabit({ name: 'Lesen', type: 'weeklyTarget', weekdays: [], targetPerWeek: 4 })
    expect(habits.habits).toHaveLength(1)
  })
})
