import type { AppEvent, AppConfig } from '@shared/types'
import { defaultConfig } from './config'

/** XP a single event is worth. Recovery and couple time never earn XP. */
export function xpForEvent(event: AppEvent, config: AppConfig = defaultConfig): number {
  const xp = config.xp
  switch (event.type) {
    case 'focus_session_completed':
      return event.kind === 'mini' ? xp.miniStart : event.kind === 'round15' ? xp.focusRound15 : xp.focusRound25
    case 'quest_completed':
      return event.size === 'small' ? xp.questSmall : event.size === 'medium' ? xp.questMedium : xp.questLarge
    case 'habit_checked':
      return xp.habitChecked
    case 'schedule_block_completed':
    case 'schedule_block_uncompleted':
      return 0
    case 'joker_used':
    case 'quest_split':
    case 'reward_redeemed':
      return 0
    case 'reward_redeemed':
      return 0
  }
}

/** Total XP over all events (append-only log). */
export function totalXp(events: AppEvent[], config: AppConfig = defaultConfig): number {
  return events.reduce((sum, event) => sum + xpForEvent(event, config), 0)
}

/** Coins earned per complete xpPerCoin block of XP, floored. */
export function coinsFromXp(total: number, config: AppConfig = defaultConfig): number {
  return Math.floor(total / config.xpPerCoin)
}

/** Coin balance: earned coins minus coins spent on redeemed rewards. */
export function coinBalance(events: AppEvent[], config: AppConfig = defaultConfig): number {
  const spent = events.reduce((sum, event) => (event.type === 'reward_redeemed' ? sum + event.cost : sum), 0)
  return coinsFromXp(totalXp(events, config), config) - spent
}
