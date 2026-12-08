import { ref } from 'vue'
import { defineStore } from 'pinia'
import type { WeeklyGoal, WeeklyGoalCounter } from '@shared/types'
import { db } from '@/db/database'
import { createEntity, notDeleted, softDelete, updateEntity } from '@/db/repo'
import { seedWeeklyGoalsIfEmpty } from '@/db/seed'

/**
 * Editable weekly goals. Only the definitions are stored; the progress for
 * a week is always derived from the event log (see the Woche view).
 * Checkable goals count the calendar events ticked off on the event itself.
 */
export const useWeeklyGoalsStore = defineStore('weeklyGoals', () => {
  const goals = ref<WeeklyGoal[]>([])
  const loaded = ref(false)

  async function load(): Promise<void> {
    await seedWeeklyGoalsIfEmpty()
    goals.value = (await db.weeklyGoals.toArray())
      .filter(notDeleted)
      .sort((a, b) => a.position - b.position || a.createdAt.localeCompare(b.createdAt))
    loaded.value = true
  }

  async function add(input: {
    title: string
    counter: WeeklyGoalCounter
    target: number
    checkable?: boolean
  }): Promise<WeeklyGoal> {
    const position = goals.value.reduce((max, goal) => Math.max(max, goal.position + 1), 0)
    const goal = await createEntity(db.weeklyGoals, { ...input, checkable: input.checkable ?? false, position })
    await load()
    return goal
  }

  async function update(
    goal: WeeklyGoal,
    patch: Partial<Pick<WeeklyGoal, 'title' | 'counter' | 'target' | 'checkable'>>,
  ): Promise<void> {
    await updateEntity<WeeklyGoal>(db.weeklyGoals, goal.id, patch)
    await load()
  }

  async function remove(goal: WeeklyGoal): Promise<void> {
    await softDelete(db.weeklyGoals, goal.id)
    await load()
  }

  return { goals, loaded, load, add, update, remove }
})
