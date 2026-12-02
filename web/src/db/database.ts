import Dexie, { type Table } from 'dexie'
import type {
  AppEvent,
  DistractionNote,
  FocusSession,
  Habit,
  Quest,
  QuestStep,
  Reward,
  ScheduleBlock,
} from '@shared/types'

export interface SettingEntry {
  key: string
  value: unknown
}

export class LifeDashboardDb extends Dexie {
  quests!: Table<Quest, string>
  questSteps!: Table<QuestStep, string>
  habits!: Table<Habit, string>
  focusSessions!: Table<FocusSession, string>
  distractionNotes!: Table<DistractionNote, string>
  scheduleBlocks!: Table<ScheduleBlock, string>
  rewards!: Table<Reward, string>
  events!: Table<AppEvent, string>
  settings!: Table<SettingEntry, string>

  constructor() {
    super('life-dashboard')
    this.version(1).stores({
      quests: 'id, dueDate, completedAt, deletedAt',
      questSteps: 'id, questId, done, deletedAt',
      habits: 'id, deletedAt',
      focusSessions: 'id, startedAt, deletedAt',
      distractionNotes: 'id, sessionId, resolved, deletedAt',
      scheduleBlocks: 'id, date, category, deletedAt',
      rewards: 'id, deletedAt',
      events: 'id, at, type',
      settings: 'key',
    })
  }
}

export const db = new LifeDashboardDb()
