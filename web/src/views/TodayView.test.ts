// @vitest-environment happy-dom
import { describe, expect, it, beforeEach } from 'vitest'
import 'fake-indexeddb/auto'
import { mount, flushPromises } from '@vue/test-utils'
import { createPinia, setActivePinia } from 'pinia'
import TodayView from './TodayView.vue'
import { useHabitsStore } from '@/stores/habits'
import { db } from '@/db/database'
import { appendEvent, createEntity, newId } from '@/db/repo'

const stubs = { RouterLink: { template: '<a><slot /></a>' }, FocusCard: { template: '<div />' } }

async function seedHabits(count: number): Promise<void> {
  const habits = useHabitsStore()
  for (let i = 0; i < count; i++) {
    await createEntity(db.habits, { name: `Habit ${i + 1}`, type: 'weeklyTarget', weekdays: [], targetPerWeek: 7 })
    // distinct createdAt so the creation order is well-defined
    await new Promise((resolve) => setTimeout(resolve, 2))
  }
  await habits.load()
}

describe('TodayView habit list', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('shows at most 5 habits and drops checked ones FIFO', async () => {
    await seedHabits(7)
    const habits = useHabitsStore()
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()

    // 7 habits: only the first 5 are visible.
    const names = (): string[] =>
      wrapper.findAll('.habit__info > span:first-child').map((n) => n.text())
    expect(names()).toEqual(['Habit 1', 'Habit 2', 'Habit 3', 'Habit 4', 'Habit 5'])

    // Check habit 1, then habit 2 later: with 5 unchecked habits left, the
    // unchecked ones (3-7) fill all slots; the checked 1 and 2 drop out.
    const now = new Date()
    const earlier = new Date(now.getTime() - 60_000).toISOString()
    await appendEvent({ id: newId(), at: earlier, type: 'habit_checked', habitId: habits.habits[0].id })
    await appendEvent({ id: newId(), at: now.toISOString(), type: 'habit_checked', habitId: habits.habits[1].id })
    const { useProfileStore } = await import('@/stores/profile')
    await useProfileStore().refresh()
    await habits.load()
    await wrapper.vm.$nextTick()

    expect(names()).toEqual(['Habit 3', 'Habit 4', 'Habit 5', 'Habit 6', 'Habit 7'])
    expect(wrapper.find('.habit-overflow').text()).toContain('+2')
  })

  it('checked habits drop out so later habits move up (6 habits, 5 checked)', async () => {
    await seedHabits(6)
    const habits = useHabitsStore()
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()
    const names = (): string[] =>
      wrapper.findAll('.habit__info > span:first-child').map((n) => n.text())
    expect(names()).toEqual(['Habit 1', 'Habit 2', 'Habit 3', 'Habit 4', 'Habit 5'])

    const { useProfileStore } = await import('@/stores/profile')
    for (const habit of habits.habits.slice(0, 5)) {
      await appendEvent({ id: newId(), at: new Date().toISOString(), type: 'habit_checked', habitId: habit.id })
    }
    await useProfileStore().refresh()
    await habits.load()
    await wrapper.vm.$nextTick()

    expect(names()).toEqual(['Habit 6'])
    expect(wrapper.find('.habit-overflow').text()).toContain('+5')
  })

  it('says "no habits" only when none exist, "none due" when today is free', async () => {
    // weekday habit that is not scheduled today
    const habits = useHabitsStore()
    const notToday = (new Date().getDay() + 1) % 7
    await createEntity(db.habits, { name: 'Nur montags', type: 'weekdays', weekdays: [notToday], targetPerWeek: 0 })
    await habits.load()
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()
    expect(wrapper.text()).toContain('Heute sind keine Habits fällig')
    expect(wrapper.text()).not.toContain('Noch keine Habits angelegt')

    // with zero habits the create hint appears
    await db.habits.clear()
    await habits.load()
    await wrapper.vm.$nextTick()
    expect(wrapper.text()).toContain('Noch keine Habits angelegt')
  })

describe('TodayView guided tour', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('the "?" button opens the tour and closing removes it', async () => {
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()

    expect(wrapper.findComponent({ name: 'FeatureTour' }).exists()).toBe(false)
    await wrapper.find('button.today-help').trigger('click')
    const tour = wrapper.findComponent({ name: 'FeatureTour' })
    expect(tour.exists()).toBe(true)
    expect(tour.props('steps')).toHaveLength(5)

    // click through all steps
    for (let i = 0; i < 5; i++) {
      await tour.find('button.tour__next').trigger('click')
    }
    expect(wrapper.findComponent({ name: 'FeatureTour' }).exists()).toBe(false)
  })
})
})
