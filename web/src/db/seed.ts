import type { ScheduleCategory } from '@shared/types'
import { db, type SettingEntry } from './database'
import { createEntity, softDelete } from './repo'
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
 * Seeds the default weekly goal from defaults.json. Called lazily by the
 * weekly goals store. Idempotent: the goal exists once its counter is
 * present, soft-deleted ones included, so a deleted default does not come
 * back. Single-flight, so concurrent loads cannot seed twice. Also removes
 * the former seeded "Erholung" default from existing installs.
 */
let seedWeeklyGoalsRun: Promise<void> | null = null

export function seedWeeklyGoalsIfEmpty(): Promise<void> {
  if (seedWeeklyGoalsRun === null) {
    seedWeeklyGoalsRun = seedWeeklyGoals().finally(() => {
      seedWeeklyGoalsRun = null
    })
  }
  return seedWeeklyGoalsRun
}

async function seedWeeklyGoals(): Promise<void> {
  const existing = await db.weeklyGoals.toArray()
  const counters = new Set(existing.map((goal) => goal.counter))
  const g = defaultConfig.weeklyGoals
  if (!counters.has('focusRounds')) {
    await createEntity(db.weeklyGoals, { title: 'Fokusrunden', counter: 'focusRounds', target: g.focusRounds, position: 0 })
  }
  // The former "Erholung" default is gone; remove it from existing installs.
  for (const goal of existing) {
    if (goal.counter === 'recoveryBlocks' && goal.title === 'Erholung' && goal.deletedAt === null) {
      await softDelete(db.weeklyGoals, goal.id)
    }
  }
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
