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

  it('updates name, type, weekdays and target of a habit', async () => {
    const habits = useHabitsStore()
    await habits.load()
    await habits.addHabit({ name: 'Bewegung', type: 'weekdays', weekdays: [1, 3, 5], targetPerWeek: 0 })
    const habit = habits.habits[0]

    await habits.updateHabit(habit, { name: 'Dehnen', type: 'weeklyTarget', weekdays: [], targetPerWeek: 3 })

    expect(habits.habits).toHaveLength(1)
    const updated = habits.habits[0]
    expect(updated.id).toBe(habit.id)
    expect(updated.name).toBe('Dehnen')
    expect(updated.type).toBe('weeklyTarget')
    expect(updated.weekdays).toEqual([])
    expect(updated.targetPerWeek).toBe(3)
  })

  it('keeps createdAt when updating and bumps updatedAt', async () => {
    const habits = useHabitsStore()
    await habits.load()
    await habits.addHabit({ name: 'Bewegung', type: 'weekdays', weekdays: [1, 3, 5], targetPerWeek: 0 })
    const habit = habits.habits[0]

    await habits.updateHabit(habit, { name: 'Bewegung', type: 'weekdays', weekdays: [2, 4], targetPerWeek: 0 })

    const updated = habits.habits[0]
    expect(updated.createdAt).toBe(habit.createdAt)
    expect(updated.updatedAt >= habit.updatedAt).toBe(true)
  })

  it('moves a habit to another display position and persists the order', async () => {
    const habits = useHabitsStore()
    await habits.load()
    for (const name of ['Erste', 'Zweite', 'Dritte']) {
      await habits.addHabit({ name, type: 'weeklyTarget', weekdays: [], targetPerWeek: 3 })
    }
    const [first, , third] = habits.habits

    await habits.moveHabit(first.id, 2)

    expect(habits.habits.map((habit) => habit.name)).toEqual(['Zweite', 'Dritte', 'Erste'])

    // The order survives a reload (persisted as a settings entry).
    const reloaded = useHabitsStore()
    await reloaded.load()
    expect(reloaded.habits.map((habit) => habit.id)).toEqual(habits.habits.map((habit) => habit.id))
  })
})
