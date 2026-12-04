// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from 'vitest'
import 'fake-indexeddb/auto'
import { mount, flushPromises } from '@vue/test-utils'
import { createPinia, setActivePinia } from 'pinia'
import WeekView from './WeekView.vue'
import { db } from '@/db/database'

const stubs = {
  RouterLink: { template: '<a><slot /></a>' },
  FeatureTour: { template: '<div />' },
}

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

describe('WeekView weekly goals', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('shows the seeded default goals and opens the edit form from the pencil', async () => {
    const wrapper = mount(WeekView, { global: { stubs } })
    await settle()

    const strip = wrapper.find('div[aria-label="Wochenziele"]')
    expect(strip.text()).toContain('Fokusrunden')
    expect(strip.text()).toContain('0/6')

    await strip.find('button[aria-label="Ziel bearbeiten: Fokusrunden"]').trigger('click')
    const nameInput = strip.find('input[aria-label="Ziel-Name"]')
    expect(nameInput.exists()).toBe(true)
    await nameInput.setValue('Fokus blöcke')
    await strip.find('input[aria-label="Ziel pro Woche"]').setValue('8')
    await strip.find('button.button--primary').trigger('click')
    await settle()

    expect(wrapper.find('div[aria-label="Wochenziele"]').text()).toContain('0/8')
  })

  it('creates a new goal and counts completed quests for it', async () => {
    const wrapper = mount(WeekView, { global: { stubs } })
    await settle()

    await wrapper.find('button.goals__add').trigger('click')
    const strip = wrapper.find('div[aria-label="Wochenziele"]')
    await strip.find('input[aria-label="Neues Ziel"]').setValue('Quests')
    await strip.find('select[aria-label="Gezählt wird"]').setValue('questsCompleted')
    await strip.find('input[aria-label="Ziel pro Woche"]').setValue('2')
    await strip.find('button.button--primary').trigger('click')
    await flushPromises()

    await db.events.add({
      id: 'e1',
      at: new Date().toISOString(),
      type: 'quest_completed',
      questId: 'q1',
      size: 'small',
    })
    const { useProfileStore } = await import('@/stores/profile')
    await useProfileStore().refresh()
    await wrapper.vm.$nextTick()

    expect(wrapper.find('div[aria-label="Wochenziele"]').text()).toContain('1/2')
  })
})
