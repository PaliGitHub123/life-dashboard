import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { AppEvent } from '@shared/types'
import { db } from '@/db/database'
import { defaultConfig } from '@/rules/config'
import { totalXp, coinBalance } from '@/rules/xp'
import { levelInfo } from '@/rules/level'
import {
  dayStreak,
  isCoupleActivity,
  isFocusActivity,
  isRecoveryActivity,
} from '@/rules/streaks'
import { dateKey } from '@/rules/dates'
import type { LevelInfo } from '@/rules/level'

/**
 * Derived profile state. XP, level, coins and streaks are never stored,
 * only computed from the append-only event log.
 */
export const useProfileStore = defineStore('profile', () => {
  const events = ref<AppEvent[]>([])
  const loaded = ref(false)
  const config = ref(defaultConfig)

  async function refresh(): Promise<void> {
    events.value = await db.events.toArray()
    loaded.value = true
  }

  const xp = computed(() => totalXp(events.value, config.value))
  const level = computed<LevelInfo>(() => levelInfo(xp.value, config.value))
  const coins = computed(() => coinBalance(events.value, config.value))

  function streak(match: (event: AppEvent) => boolean): number {
    return dayStreak(events.value, match, dateKey(new Date()))
  }

  const focusStreak = computed(() => streak(isFocusActivity))
  const recoveryStreak = computed(() => streak(isRecoveryActivity))
  const coupleStreak = computed(() => streak(isCoupleActivity))

  return { events, loaded, config, refresh, xp, level, coins, focusStreak, recoveryStreak, coupleStreak }
})
