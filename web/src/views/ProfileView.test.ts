// @vitest-environment happy-dom
import { describe, expect, it, beforeEach } from 'vitest'
import 'fake-indexeddb/auto'
import { mount, flushPromises } from '@vue/test-utils'
import { createPinia, setActivePinia } from 'pinia'
import ProfileView from './ProfileView.vue'
import { useHabitsStore } from '@/stores/habits'

// RouterLink is used in the view; stub it.
const globalStubs = { RouterLink: { template: '<a><slot /></a>' } }

describe('ProfileView habit form', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all((await import('@/db/database')).db.tables.map((t) => t.clear()))
  })

  it('adds a weekday habit from the form', async () => {
    const wrapper = mount(ProfileView, { global: { stubs: globalStubs } })
    await flushPromises()
    const habits = useHabitsStore()
    await habits.load()
    expect(habits.habits).toHaveLength(0)

    const nameInput = wrapper.find('input[aria-label="Habit-Name"]')
    await nameInput.setValue('Bewegung')
    const form = wrapper.find('form.habit-form')
    await form.trigger('submit')
    await flushPromises()

    await habits.load()
    expect(habits.habits).toHaveLength(1)
    expect(habits.habits[0].type).toBe('weekdays')
    expect(habits.habits[0].weekdays).toEqual([1, 3, 5])
  })

  it('selects all weekdays with the select-all button', async () => {
    const wrapper = mount(ProfileView, { global: { stubs: globalStubs } })
    await flushPromises()
    const selectAll = wrapper.find('button[aria-label="Alle Wochentage auswählen"]')
    expect(selectAll.exists()).toBe(true)
    await selectAll.trigger('click')
    const nameInput = wrapper.find('input[aria-label="Habit-Name"]')
    await nameInput.setValue('Alles')
    await wrapper.find('form.habit-form').trigger('submit')
    await flushPromises()
    const habits = useHabitsStore()
    await habits.load()
    expect(habits.habits[0].weekdays).toEqual([1, 2, 3, 4, 5, 6, 0])
  })
})
