import { describe, expect, it } from 'vitest'
import {
  COMPASS_LOST_TOUR_STEPS,
  COMPASS_TOUR_STEPS,
  PROFILE_TOUR_STEPS,
  QUESTS_TOUR_STEPS,
  TODAY_TOUR_STEPS,
  WEEK_TOUR_STEPS,
  type TourStep,
} from './tour'

const ALL_TOURS: Record<string, TourStep[]> = {
  today: TODAY_TOUR_STEPS,
  quests: QUESTS_TOUR_STEPS,
  week: WEEK_TOUR_STEPS,
  profile: PROFILE_TOUR_STEPS,
  compass: COMPASS_TOUR_STEPS,
  compassLost: COMPASS_LOST_TOUR_STEPS,
}

describe('tour configuration', () => {
  it('every step has a title, text and at most one selector, all unique per tour', () => {
    for (const [name, steps] of Object.entries(ALL_TOURS)) {
      expect(steps.length, name).toBeGreaterThan(0)
      const selectors = steps.map((step) => step.selector).filter((s) => s !== undefined)
      expect(new Set(selectors).size, name).toBe(selectors.length)
      for (const step of steps) {
        expect(step.title.trim().length, name).toBeGreaterThan(0)
        expect(step.text.trim().length, name).toBeGreaterThan(0)
      }
    }
  })

  it('no tour text contains an em or en dash', () => {
    for (const steps of Object.values(ALL_TOURS)) {
      for (const step of steps) {
        expect(step.text).not.toMatch(/[—–]/)
      }
    }
  })
})
