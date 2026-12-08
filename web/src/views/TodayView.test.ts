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

/**
 * IndexedDB operations need several macrotask turns; one flushPromises is
 * not enough for the view's onMounted chain.
 */
async function settle(): Promise<void> {
  for (let i = 0; i < 5; i++) {
    await flushPromises()
    await new Promise((resolve) => setTimeout(resolve, 0))
  }
}

/**
 * Earlier tests leave async writes in flight (the fire-and-forget store
 * loads of mounted views). Drain them and clear again, so a stale seed
 * cannot land inside the next test.
 */
async function clearTables(): Promise<void> {
  await Promise.all(db.tables.map((table) => table.clear()))
  await settle()
  await Promise.all(db.tables.map((table) => table.clear()))
}

async function seedHabits(count: number): Promise<void> {
  // Explicit, well-spaced createdAt values: relying on timers made the
  // creation order nondeterministic under test load.
  const base = Date.now() - count * 60_000
  for (let i = 0; i < count; i++) {
    const createdAt = new Date(base + i * 60_000).toISOString()
    await db.habits.add({
      id: crypto.randomUUID(),
      createdAt,
      updatedAt: createdAt,
      deletedAt: null,
      name: `Habit ${i + 1}`,
      type: 'weeklyTarget',
      weekdays: [],
      targetPerWeek: 7,
    })
  }
  await useHabitsStore().load()
}

describe('TodayView habit list', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await clearTables()
  })

  it('shows 3 habits, hides the rest behind a toggle, and checked ones slide down', async () => {
    await seedHabits(7)
    const habits = useHabitsStore()
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()

    // 7 habits: only the first 3 are visible, the rest is behind the toggle.
    const names = (): string[] =>
      wrapper.findAll('.habit__info > span:first-child').map((n) => n.text())
    expect(names()).toEqual(['Habit 1', 'Habit 2', 'Habit 3'])
    expect(wrapper.find('.habit-toggle').text()).toContain('(4)')

    // Check habit 1, then habit 2 later: the unchecked habits (3-7) stay in
    // front, the checked ones slide to the bottom.
    const now = new Date()
    const earlier = new Date(now.getTime() - 60_000).toISOString()
    await appendEvent({ id: newId(), at: earlier, type: 'habit_checked', habitId: habits.habits[0].id })
    await appendEvent({ id: newId(), at: now.toISOString(), type: 'habit_checked', habitId: habits.habits[1].id })
    const { useProfileStore } = await import('@/stores/profile')
    await useProfileStore().refresh()
    await habits.load()
    await wrapper.vm.$nextTick()

    expect(names()).toEqual(['Habit 3', 'Habit 4', 'Habit 5'])
    expect(wrapper.find('.habit-toggle').text()).toContain('(4)')

    // The toggle reveals the rest: checked habits at the bottom.
    await wrapper.find('.habit-toggle').trigger('click')
    expect(names()).toEqual(['Habit 3', 'Habit 4', 'Habit 5', 'Habit 6', 'Habit 7', 'Habit 1', 'Habit 2'])
    expect(wrapper.find('.habit-toggle').text()).toContain('Weniger anzeigen')
  })

  it('checked habits slide down so later habits move up (6 habits, 5 checked)', async () => {
    await seedHabits(6)
    const habits = useHabitsStore()
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()
    const names = (): string[] =>
      wrapper.findAll('.habit__info > span:first-child').map((n) => n.text())
    expect(names()).toEqual(['Habit 1', 'Habit 2', 'Habit 3'])

    const { useProfileStore } = await import('@/stores/profile')
    for (const habit of habits.habits.slice(0, 5)) {
      await appendEvent({ id: newId(), at: new Date().toISOString(), type: 'habit_checked', habitId: habit.id })
    }
    await useProfileStore().refresh()
    await habits.load()
    await wrapper.vm.$nextTick()

    // Habit 6 is the only unchecked one and takes the first slot; the
    // checked ones slide down and fill the remaining slots.
    expect(names()).toEqual(['Habit 6', 'Habit 1', 'Habit 2'])
    expect(wrapper.find('.habit-toggle').text()).toContain('(3)')

    await wrapper.find('.habit-toggle').trigger('click')
    expect(names()).toEqual(['Habit 6', 'Habit 1', 'Habit 2', 'Habit 3', 'Habit 4', 'Habit 5'])
  })

  it('shows every habit without a toggle when there are at most 3', async () => {
    await seedHabits(2)
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()
    const names = (): string[] =>
      wrapper.findAll('.habit__info > span:first-child').map((n) => n.text())
    expect(names()).toEqual(['Habit 1', 'Habit 2'])
    expect(wrapper.find('.habit-toggle').exists()).toBe(false)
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
})

describe('TodayView weekly goal forecast', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await clearTables()
  })

  it('forecasts what is left for the weekly goals and updates after events', async () => {
    const wrapper = mount(TodayView, { global: { stubs } })
    await settle()

    const forecast = () => wrapper.find('section[aria-label="Wochenziel-Prognose"]')
    // the two seeded default goals are open, so both appear
    expect(forecast().text()).toContain('Fokusrunden')
    expect(forecast().text()).toContain('Erholung')

    // a completed focus round reduces the remaining focus rounds by one
    await appendEvent({
      id: newId(),
      at: new Date().toISOString(),
      type: 'focus_session_completed',
      sessionId: 's1',
      kind: 'round15',
    })
    const { useProfileStore } = await import('@/stores/profile')
    await useProfileStore().refresh()
    await wrapper.vm.$nextTick()

    expect(forecast().text()).toContain('5 von 6 Fokusrunden')
  })

  it('shows the all-done state when every goal is reached', async () => {
    const wrapper = mount(TodayView, { global: { stubs } })
    await settle()

    // reach the defaults: 6 focus rounds and 3 recovery blocks
    for (let i = 0; i < 6; i++) {
      await appendEvent({
        id: newId(),
        at: new Date().toISOString(),
        type: 'focus_session_completed',
        sessionId: `s${i}`,
        kind: 'round15',
      })
    }
    for (let i = 0; i < 3; i++) {
      await appendEvent({
        id: newId(),
        at: new Date().toISOString(),
        type: 'schedule_block_completed',
        blockId: `b${i}`,
        category: 'recovery',
      })
    }
    const { useProfileStore } = await import('@/stores/profile')
    await useProfileStore().refresh()
    await wrapper.vm.$nextTick()

    expect(wrapper.find('section[aria-label="Wochenziel-Prognose"]').text()).toContain(
      'Alle Wochenziele für diese Woche sind geschafft',
    )
  })
})

describe('TodayView guided tour', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await clearTables()
  })

  it('the "?" button opens the tour and closing removes it', async () => {
    const wrapper = mount(TodayView, { global: { stubs } })
    await flushPromises()

    expect(wrapper.findComponent({ name: 'FeatureTour' }).exists()).toBe(false)
    await wrapper.find('button.page-help').trigger('click')
    const tour = wrapper.findComponent({ name: 'FeatureTour' })
    expect(tour.exists()).toBe(true)
    expect(tour.props('steps')).toHaveLength(6)

    // click through all steps
    for (let i = 0; i < 6; i++) {
      await tour.find('button.tour__next').trigger('click')
    }
    expect(wrapper.findComponent({ name: 'FeatureTour' }).exists()).toBe(false)
  })
})
