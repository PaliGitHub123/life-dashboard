// @vitest-environment happy-dom
import { describe, expect, it } from 'vitest'
import { mount } from '@vue/test-utils'
import FeatureTour from './FeatureTour.vue'
import { TODAY_TOUR_STEPS } from '@/config/tour'

describe('FeatureTour', () => {
  it('shows the first step with counter, skip and next', () => {
    const wrapper = mount(FeatureTour, { props: { steps: TODAY_TOUR_STEPS } })
    expect(wrapper.text()).toContain('Termine')
    expect(wrapper.text()).toContain(`1/${TODAY_TOUR_STEPS.length}`)
    expect(wrapper.find('button.button--ghost').text()).toBe('Überspringen')
    expect(wrapper.find('button.tour__next').text()).toBe('Weiter')
  })

  it('advances through all steps and closes on the last one', async () => {
    const wrapper = mount(FeatureTour, { props: { steps: TODAY_TOUR_STEPS } })
    for (let i = 1; i < TODAY_TOUR_STEPS.length; i++) {
      await wrapper.find('button.tour__next').trigger('click')
      expect(wrapper.text()).toContain(`${i + 1}/${TODAY_TOUR_STEPS.length}`)
      expect(wrapper.text()).toContain(TODAY_TOUR_STEPS[i].title)
    }
    expect(wrapper.find('button.tour__next').text()).toBe('Fertig')
    await wrapper.find('button.tour__next').trigger('click')
    expect(wrapper.emitted('close')).toHaveLength(1)
  })

  it('the skip button closes immediately', async () => {
    const wrapper = mount(FeatureTour, { props: { steps: TODAY_TOUR_STEPS } })
    await wrapper.find('button.button--ghost').trigger('click')
    expect(wrapper.emitted('close')).toHaveLength(1)
  })

  it('falls back to a centered popup when the target is missing', async () => {
    const wrapper = mount(FeatureTour, {
      props: { steps: [{ title: 'Nirgends', text: 'Kein Ziel.', selector: '.does-not-exist' }] },
      attachTo: document.body,
    })
    await wrapper.vm.$nextTick()
    expect(wrapper.text()).toContain('Kein Ziel.')
    expect(wrapper.find('.tour__spotlight').exists()).toBe(false)
    wrapper.unmount()
  })
})
