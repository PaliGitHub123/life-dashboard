// @vitest-environment happy-dom
import { describe, expect, it, beforeEach } from 'vitest'
import 'fake-indexeddb/auto'
import { mount, flushPromises, type VueWrapper } from '@vue/test-utils'
import { createPinia, setActivePinia } from 'pinia'
import CompassView from './CompassView.vue'
import ProfileView from './ProfileView.vue'
import { db } from '@/db/database'

// RouterLink is used in the views; stub it.
const globalStubs = { RouterLink: { template: '<a><slot /></a>' } }

/** IndexedDB callbacks settle outside the microtask queue; give them a tick. */
async function settle(wrapper: VueWrapper): Promise<void> {
  await flushPromises()
  await new Promise((resolve) => setTimeout(resolve, 10))
  await flushPromises()
  void wrapper
}

describe('CompassView', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('saves each why field on its own', async () => {
    const wrapper = mount(CompassView, { global: { stubs: globalStubs } })
    await settle(wrapper)

    // setValue already fires a change event; the field is saved on its own.
    await wrapper.find('textarea[aria-label="Warum mache ich xyz?"]').setValue('Weil ich Dinge bauen will.')
    await settle(wrapper)

    const entries = (await db.compassEntries.toArray()).filter((candidate) => candidate.deletedAt === null)
    expect(entries).toHaveLength(1)
    expect(entries[0].whyStudy).toBe('Weil ich Dinge bauen will.')
    expect(entries[0].wantToReach).toBe('')
    expect(entries[0].whatExcited).toBe('')
  })

  it('edits a question and falls back to the default when it is cleared', async () => {
    const wrapper = mount(CompassView, { global: { stubs: globalStubs } })
    await settle(wrapper)

    await wrapper.find('button[aria-label="Frage 1 bearbeiten"]').trigger('click')
    await wrapper.find('input[aria-label="Frage 1 anpassen"]').setValue('Warum lerne ich Japanisch?')
    await wrapper.find('form.why-question-edit').trigger('submit')
    await settle(wrapper)

    const entries = (await db.compassEntries.toArray()).filter((candidate) => candidate.deletedAt === null)
    expect(entries[0].whyStudyQuestion).toBe('Warum lerne ich Japanisch?')
    // The custom question shows as label and textarea label.
    expect(wrapper.text()).toContain('Warum lerne ich Japanisch?')
    expect(wrapper.find('textarea[aria-label="Warum lerne ich Japanisch?"]').exists()).toBe(true)

    // Clearing the question restores the default wording.
    await wrapper.find('button[aria-label="Frage 1 bearbeiten"]').trigger('click')
    await wrapper.find('input[aria-label="Frage 1 anpassen"]').setValue('')
    await wrapper.find('form.why-question-edit').trigger('submit')
    await settle(wrapper)

    expect(wrapper.text()).toContain('Warum mache ich xyz?')
    const cleared = (await db.compassEntries.toArray()).filter((candidate) => candidate.deletedAt === null)
    expect(cleared[0].whyStudyQuestion).toBe('')
  })

  it('adds a milestone and highlights the next open one', async () => {
    const wrapper = mount(CompassView, { global: { stubs: globalStubs } })
    await settle(wrapper)

    await wrapper.find('input[aria-label="Zwischenziel Titel"]').setValue('Semester 3')
    await wrapper.find('input[aria-label="Zwischenziel Datum"]').setValue('2099-06-01')
    await wrapper.find('form.milestone-form').trigger('submit')
    await settle(wrapper)

    const milestones = wrapper.findAll('.milestone')
    expect(milestones).toHaveLength(1)
    expect(milestones[0].classes()).toContain('milestone--next')
    expect(milestones[0].text()).toContain('Semester 3')
  })

  it('edits a milestone after it was created', async () => {
    const wrapper = mount(CompassView, { global: { stubs: globalStubs } })
    await settle(wrapper)

    await wrapper.find('input[aria-label="Zwischenziel Titel"]').setValue('Semester 3')
    await wrapper.find('input[aria-label="Zwischenziel Datum"]').setValue('2099-06-01')
    await wrapper.find('form.milestone-form').trigger('submit')
    await settle(wrapper)

    await wrapper.find('button[aria-label="Zwischenziel bearbeiten: Semester 3"]').trigger('click')
    await wrapper.find('input[aria-label="Zwischenziel Titel"]').setValue('Prüfung Algo')
    await wrapper.find('select[aria-label="Zwischenziel Art"]').setValue('exam')
    await wrapper.find('form.milestone-form').trigger('submit')
    await settle(wrapper)

    const milestones = wrapper.findAll('.milestone')
    expect(milestones).toHaveLength(1)
    expect(milestones[0].text()).toContain('Prüfung Algo')
    expect(milestones[0].text()).toContain('Prüfung')

    const stored = (await db.milestones.toArray()).find((m) => m.deletedAt === null)
    expect(stored?.title).toBe('Prüfung Algo')
    expect(stored?.kind).toBe('exam')
  })

  it('asks to create a fun task when restarting with an empty list', async () => {
    const wrapper = mount(CompassView, { global: { stubs: globalStubs } })
    await settle(wrapper)

    await wrapper.find('button[aria-label="Kleiner Neustart starten"]').trigger('click')
    await settle(wrapper)

    expect(wrapper.text()).toContain('Noch keine Spaßaufgabe vorhanden. Leg zuerst eine an.')
  })
})

describe('ProfileView compass hint', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('shows the once-only hint on first visit and hides it after dismissing', async () => {
    const wrapper = mount(ProfileView, { global: { stubs: globalStubs } })
    await settle(wrapper)
    expect(wrapper.find('.compass-hint').exists()).toBe(true)
    expect(wrapper.text()).toContain('Schreib dein Warum auf, solange du motiviert bist.')

    await wrapper.find('.compass-hint .button').trigger('click')
    await settle(wrapper)
    expect(wrapper.find('.compass-hint').exists()).toBe(false)
    expect((await db.settings.get('compassHintSeen'))?.value).toBe(true)
  })

  it('stays hidden on later visits', async () => {
    await db.settings.put({ key: 'compassHintSeen', value: true })
    const wrapper = mount(ProfileView, { global: { stubs: globalStubs } })
    await settle(wrapper)
    expect(wrapper.find('.compass-hint').exists()).toBe(false)
  })
})
