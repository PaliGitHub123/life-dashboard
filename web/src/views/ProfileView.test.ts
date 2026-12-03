// @vitest-environment happy-dom
import { describe, expect, it, beforeEach } from 'vitest'
import 'fake-indexeddb/auto'
import { mount, flushPromises } from '@vue/test-utils'
import { createPinia, setActivePinia } from 'pinia'
import ProfileView from './ProfileView.vue'
import FocusStartModal from '@/components/FocusStartModal.vue'
import { useHabitsStore } from '@/stores/habits'
import { useFocusStore } from '@/stores/focus'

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

  it('starts with the breathing reminder and saves up to four additional reminders', async () => {
    const wrapper = mount(ProfileView, { global: { stubs: globalStubs } })
    await flushPromises()
    const focus = useFocusStore()
    expect(focus.reminders).toEqual(['Kurz durchatmen'])

    const reminderInput = wrapper.find('input[aria-label="Neue Fokus-Erinnerung"]')
    for (let index = 1; index <= 4; index++) {
      await reminderInput.setValue(`Erinnerung ${index}`)
      await wrapper.find('form.reminder-form').trigger('submit')
      await flushPromises()
    }

    expect(focus.reminders).toEqual([
      'Kurz durchatmen',
      'Erinnerung 1',
      'Erinnerung 2',
      'Erinnerung 3',
      'Erinnerung 4',
    ])
    expect(wrapper.find('input[aria-label="Neue Fokus-Erinnerung"]').exists()).toBe(false)
    const { db } = await import('@/db/database')
    expect((await db.settings.get('focusReminders'))?.value).toEqual(focus.reminders)
  })

  it('only enables starting the timer after every reminder is checked', async () => {
    const focus = useFocusStore()
    await focus.saveReminders([
      'Kurz durchatmen',
      'Wasser trinken',
      'Handy weglegen',
      'Schreibtisch frei machen',
      'Unterlagen bereitlegen',
    ])
    const wrapper = mount(FocusStartModal)
    const startButton = wrapper.find('.button--action')
    const checkboxes = wrapper.findAll('input[type="checkbox"]')

    expect(checkboxes).toHaveLength(5)
    expect((startButton.element as HTMLButtonElement).disabled).toBe(true)

    for (const checkbox of checkboxes.slice(0, -1)) {
      await checkbox.setValue(true)
      expect((startButton.element as HTMLButtonElement).disabled).toBe(true)
    }

    await checkboxes[checkboxes.length - 1].setValue(true)
    expect((startButton.element as HTMLButtonElement).disabled).toBe(false)
  })
})
