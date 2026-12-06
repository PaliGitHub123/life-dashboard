// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from 'vitest'
import 'fake-indexeddb/auto'
import { mount, flushPromises } from '@vue/test-utils'
import { createPinia, setActivePinia } from 'pinia'
import { createRouter, createMemoryHistory } from 'vue-router'
import CompassLostView from './CompassLostView.vue'
import { db } from '@/db/database'
import { useCompassStore } from '@/stores/compass'
import { useFocusStore } from '@/stores/focus'

const globalStubs = { RouterLink: { template: '<a><slot /></a>' } }

const router = createRouter({
  history: createMemoryHistory(),
  routes: [
    { path: '/', name: 'today', component: { template: '<div />' } },
    { path: '/compass', name: 'compass', component: { template: '<div />' } },
    { path: '/compass/lost', name: 'compass-lost', component: CompassLostView },
  ],
})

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

function mountView() {
  return mount(CompassLostView, { global: { plugins: [router], stubs: globalStubs } })
}

describe('CompassLostView', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('shows the friendly empty state without any data', async () => {
    const wrapper = mountView()
    await settle()
    expect(wrapper.text()).toContain('Es geht los, sobald du die erste Runde machst.')
    expect(wrapper.text()).toContain('Noch kein Zwischenziel angelegt.')
  })

  it('shows the saved why, achievements and the next milestone read-only', async () => {
    const compass = useCompassStore()
    await compass.load()
    await compass.saveEntryField('whyStudy', 'Weil ich Dinge bauen will, die laufen.')
    await compass.addMilestone({ title: 'Bachelorarbeit', date: '2099-06-01', kind: 'exam' })
    await db.events.add({
      id: 'e1',
      at: new Date().toISOString(),
      type: 'quest_completed',
      questId: 'q1',
      size: 'small',
    })

    const wrapper = mountView()
    await settle()

    expect(wrapper.text()).toContain('Weil ich Dinge bauen will, die laufen.')
    expect(wrapper.text()).toContain('Bachelorarbeit')
    expect(wrapper.text()).toContain('1 erledigte Quests')
    // read-only: no inputs anywhere
    expect(wrapper.findAll('input')).toHaveLength(0)
    expect(wrapper.findAll('textarea')).toHaveLength(0)
  })

  it('shows custom questions instead of the default wording', async () => {
    const compass = useCompassStore()
    await compass.load()
    await compass.saveEntryField('whyStudy', 'Weil ich Dinge bauen will, die laufen.')
    await compass.saveEntryField('whyStudyQuestion', 'Warum lerne ich Japanisch?')

    const wrapper = mountView()
    await settle()

    expect(wrapper.text()).toContain('Warum lerne ich Japanisch?')
    expect(wrapper.text()).toContain('Weil ich Dinge bauen will, die laufen.')
    // The untouched fields keep their default questions.
    expect(wrapper.text()).toContain('Was will ich damit erreichen?')
    expect(wrapper.text()).not.toContain('Warum mache ich xyz?')
  })

  it('formats fractional focus minutes as whole minutes and hours', async () => {
    // A 25-minute round ends with fractional minutes (seconds / 60).
    await db.focusSessions.add({
      id: 's1',
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      deletedAt: null,
      startedAt: new Date().toISOString(),
      endedAt: new Date().toISOString(),
      kind: 'round25',
      minutes: 410.1333333333333,
      counted: true,
    })
    await db.events.add({
      id: 'e1',
      at: new Date().toISOString(),
      type: 'focus_session_completed',
      sessionId: 's1',
      kind: 'round25',
    })

    const wrapper = mountView()
    await settle()

    expect(wrapper.text()).toContain('6:50 Stunden')
    expect(wrapper.text()).not.toContain('1333333333')
  })

  it('the restart button asks to create a fun task first when the list is empty', async () => {
    const wrapper = mountView()
    await settle()
    await wrapper.find('button.restart').trigger('click')
    await settle()
    expect(wrapper.text()).toContain('Noch keine Spaßaufgaben')
    expect(useFocusStore().session).toBeNull()
  })

  it('the restart button starts a 15-minute focus round with a random fun task', async () => {
    const compass = useCompassStore()
    await compass.load()
    await compass.addFunTask('Mit einer kleinen Idee spielen')

    const wrapper = mountView()
    await settle()
    await wrapper.find('button.restart').trigger('click')
    await settle()

    const focus = useFocusStore()
    expect(focus.session).not.toBeNull()
    expect(focus.mode).toBe('15/5')
  })
})
