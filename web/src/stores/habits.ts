import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { AppEvent, Habit } from '@shared/types'
import { db } from '@/db/database'
import { appendEvent, createEntity, newId, notDeleted, softDelete, updateEntity } from '@/db/repo'
import { getSetting, setSetting } from '@/db/seed'
import { dateKey, isoWeekId } from '@/rules/dates'
import { habitStreak } from '@/rules/streaks'
import { useProfileStore } from './profile'

export const useHabitsStore = defineStore('habits', () => {
  const profile = useProfileStore()
  const habits = ref<Habit[]>([])
  const loaded = ref(false)
  /** Manually reordered habit ids; habits not listed keep their createdAt order. */
  const habitOrder = ref<string[]>([])

  const WEEKDAY_LABELS = ['So', 'Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa']

  async function load(): Promise<void> {
    const all = (await db.habits.toArray()).filter(notDeleted)
    habitOrder.value = (await getSetting<string[]>('habitOrder')) ?? []
    habits.value = sortHabits(all)
    loaded.value = true
  }

  function sortHabits(all: Habit[]): Habit[] {
    return [...all].sort((a, b) => {
      const indexA = habitOrder.value.indexOf(a.id)
      const indexB = habitOrder.value.indexOf(b.id)
      if (indexA !== -1 && indexB !== -1) return indexA - indexB
      if (indexA !== -1) return -1
      if (indexB !== -1) return 1
      return a.createdAt.localeCompare(b.createdAt)
    })
  }

  /**
   * Moves a habit to the given index in the display order and stores the
   * full id list as a settings entry (web: like the split prompts).
   */
  async function moveHabit(habitId: string, toIndex: number): Promise<void> {
    const ids = habits.value.map((habit) => habit.id)
    const from = ids.indexOf(habitId)
    if (from === -1) return
    const target = Math.max(0, Math.min(ids.length - 1, toIndex))
    if (target === from) return
    const [moved] = ids.splice(from, 1)
    ids.splice(target, 0, moved)
    habitOrder.value = ids
    await setSetting('habitOrder', ids)
    habits.value = sortHabits(await db.habits.toArray().then((rows) => rows.filter(notDeleted)))
  }

  function checksFor(habitId: string): AppEvent[] {
    return profile.events.filter((event) => event.type === 'habit_checked' && event.habitId === habitId)
  }

  function jokersUsedThisWeek(habitId: string): number {
    const week = isoWeekId(dateKey(new Date()))
    return profile.events.filter(
      (event) => event.type === 'joker_used' && event.habitId === habitId && isoWeekId(dateKey(event.at)) === week,
    ).length
  }

  function checkedToday(habitId: string): boolean {
    const today = dateKey(new Date())
    return checksFor(habitId).some((event) => dateKey(event.at) === today)
  }

  function streakFor(habit: Habit): number {
    return habitStreak({ habit, events: profile.events, today: dateKey(new Date()) })
  }

  /** A habit is due today if it has fixed weekdays including today, or a weekly target. */
  function isDueToday(habit: Habit): boolean {
    if (habit.type === 'weekdays') return habit.weekdays.includes(new Date().getDay())
    return true
  }

  const habitsToday = computed(() => habits.value.filter(isDueToday))

  async function addHabit(input: {
    name: string
    type: Habit['type']
    weekdays: number[]
    targetPerWeek: number
  }): Promise<void> {
    await createEntity(db.habits, input)
    await load()
  }

  /** Updating name, type, weekdays or target keeps id, streak and events. */
  async function updateHabit(
    habit: Habit,
    input: { name: string; type: Habit['type']; weekdays: number[]; targetPerWeek: number },
  ): Promise<void> {
    await updateEntity(db.habits, habit.id, input)
    await load()
  }

  async function deleteHabit(habit: Habit): Promise<void> {
    await softDelete(db.habits, habit.id)
    await load()
  }

  /** Checking is idempotent per day; XP events only go out once. */
  async function checkHabit(habit: Habit): Promise<void> {
    if (checkedToday(habit.id)) return
    const now = new Date().toISOString()
    await appendEvent({ id: newId(), at: now, type: 'habit_checked', habitId: habit.id })
    await profile.refresh()
  }

  async function useJoker(habit: Habit): Promise<void> {
    if (jokersUsedThisWeek(habit.id) > 0) return
    await appendEvent({ id: newId(), at: new Date().toISOString(), type: 'joker_used', habitId: habit.id })
    await profile.refresh()
  }

  function weekdayLabel(day: number): string {
    return WEEKDAY_LABELS[day]
  }

  return {
    habits,
    loaded,
    load,
    habitsToday,
    moveHabit,
    checksFor,
    checkedToday,
    streakFor,
    jokersUsedThisWeek,
    addHabit,
    updateHabit,
    deleteHabit,
    checkHabit,
    useJoker,    weekdayLabel,
  }
})
