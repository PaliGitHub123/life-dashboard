import type { ScheduleCategory } from '@shared/types'
import { db, type SettingEntry } from './database'
import { createEntity } from './repo'
import { defaultConfig } from '@/rules/config'

/** Editable weekly plan sample data (job shifts are suggestions only). */
export interface PlanTemplateEntry {
  /** 1 = Monday .. 7 = Sunday */
  weekday: number
  start: string
  end: string
  category: ScheduleCategory
  title: string | null
  tentative: boolean
}

export const weeklyPlanTemplate: PlanTemplateEntry[] = [
  { weekday: 1, start: '08:15', end: '11:45', category: 'uni', title: null, tentative: false },
  { weekday: 1, start: '12:30', end: '18:30', category: 'job', title: null, tentative: true },
  { weekday: 2, start: '08:15', end: '13:15', category: 'uni', title: null, tentative: false },
  { weekday: 2, start: '14:00', end: '17:00', category: 'job', title: null, tentative: true },
  { weekday: 3, start: '11:45', end: '17:15', category: 'uni', title: null, tentative: false },
  { weekday: 4, start: '08:15', end: '14:00', category: 'uni', title: 'oder 12:30-15:00 (wechselt)', tentative: false },
  { weekday: 4, start: '15:30', end: '18:30', category: 'job', title: null, tentative: true },
  { weekday: 5, start: '08:15', end: '15:30', category: 'uni', title: null, tentative: false },
]

export async function getSetting<T>(key: string): Promise<T | undefined> {
  const entry: SettingEntry | undefined = await db.settings.get(key)
  return entry?.value as T | undefined
}

export async function setSetting(key: string, value: unknown): Promise<void> {
  await db.settings.put({ key, value })
}

/**
 * Seeds the weekly plan for the current week on first start.
 * The plan itself stays editable in the Woche view.
 */
export async function seedIfEmpty(today: string): Promise<void> {
  if ((await getSetting('seeded')) === true) return
  const monday = weekMonday(today)
  for (const entry of weeklyPlanTemplate) {
    const offset = entry.weekday - 1
    const date = addDays(monday, offset)
    await createEntity(db.scheduleBlocks, {
      date,
      start: entry.start,
      end: entry.end,
      category: entry.category,
      title: entry.title,
      tentative: entry.tentative,
      done: false,
      repeat: 'none',
      repeatOf: null,
      color: null,
    })
  }
  await setSetting('seeded', true)
}

/**
 * Seeds the three default weekly goals from defaults.json. Called lazily by
 * the weekly goals store when the table is empty, so existing installs get
 * the defaults once without duplicating them.
 */
export async function seedWeeklyGoalsIfEmpty(): Promise<void> {
  const existing = (await db.weeklyGoals.toArray()).filter((goal) => goal.deletedAt === null)
  if (existing.length > 0) return
  const g = defaultConfig.weeklyGoals
  await createEntity(db.weeklyGoals, { title: 'Fokusrunden', counter: 'focusRounds', target: g.focusRounds, position: 0 })
  await createEntity(db.weeklyGoals, { title: 'Erholung', counter: 'recoveryBlocks', target: g.recoveryBlocks, position: 1 })
  await createEntity(db.weeklyGoals, { title: 'Zu zweit', counter: 'coupleBlocks', target: g.coupleBlocks, position: 2 })
}

function weekMonday(today: string): string {
  const date = new Date(`${today}T00:00:00`)
  const offset = (date.getDay() + 6) % 7
  date.setDate(date.getDate() - offset)
  return toKey(date)
}

function addDays(key: string, n: number): string {
  const date = new Date(`${key}T00:00:00`)
  date.setDate(date.getDate() + n)
  return toKey(date)
}

function toKey(date: Date): string {
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${date.getFullYear()}-${month}-${day}`
}
