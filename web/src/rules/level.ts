import type { AppConfig } from '@shared/types'
import { defaultConfig } from './config'

export interface LevelInfo {
  level: number
  /** XP already earned within the current level */
  xpIntoLevel: number
  /** XP needed to advance from the current level to the next */
  xpForNextLevel: number
  /** XP needed in total to reach the next level */
  xpTotalForNextLevel: number
}

/** Total XP needed to reach level n: base * n * (n + 1) / 2 (cumulative). */
export function totalXpForLevel(level: number, config: AppConfig = defaultConfig): number {
  return (config.levelBase * level * (level + 1)) / 2
}

/** Level for a total XP amount; level 0 below the first threshold. */
export function levelFromXp(xp: number, config: AppConfig = defaultConfig): number {
  let level = 0
  while (totalXpForLevel(level + 1, config) <= xp) {
    level++
  }
  return level
}

export function levelInfo(xp: number, config: AppConfig = defaultConfig): LevelInfo {
  const level = levelFromXp(xp, config)
  const currentThreshold = totalXpForLevel(level, config)
  const nextThreshold = totalXpForLevel(level + 1, config)
  return {
    level,
    xpIntoLevel: xp - currentThreshold,
    xpForNextLevel: nextThreshold - currentThreshold,
    xpTotalForNextLevel: nextThreshold,
  }
}
