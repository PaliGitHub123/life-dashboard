import Dexie, { type Table } from 'dexie'
import type {
  AppEvent,
  CompassEntry,
  DistractionNote,
  FocusSession,
  FunTask,
  Habit,
  Milestone,
  Quest,
  QuestCategory,
  QuestStep,
  Reward,
  ScheduleBlock,
  WeeklyGoal,
} from '@shared/types'

export interface SettingEntry {
  key: string
  value: unknown
}

export class LifeDashboardDb extends Dexie {
  quests!: Table<Quest, string>
  questCategories!: Table<QuestCategory, string>
  questSteps!: Table<QuestStep, string>
  habits!: Table<Habit, string>
  focusSessions!: Table<FocusSession, string>
  distractionNotes!: Table<DistractionNote, string>
  scheduleBlocks!: Table<ScheduleBlock, string>
  rewards!: Table<Reward, string>
  events!: Table<AppEvent, string>
  settings!: Table<SettingEntry, string>
  compassEntries!: Table<CompassEntry, string>
  milestones!: Table<Milestone, string>
  funTasks!: Table<FunTask, string>
  weeklyGoals!: Table<WeeklyGoal, string>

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
    this.version(2).stores({
      quests: 'id, dueDate, completedAt, deletedAt, categoryId',
      questCategories: 'id, deletedAt',
      questSteps: 'id, questId, done, deletedAt',
      habits: 'id, deletedAt',
      focusSessions: 'id, startedAt, deletedAt',
      distractionNotes: 'id, sessionId, resolved, deletedAt',
      scheduleBlocks: 'id, date, category, deletedAt',
      rewards: 'id, deletedAt',
      events: 'id, at, type',
      settings: 'key',
    }).upgrade(async (transaction) => {
      await transaction.table('quests').toCollection().modify((quest: Quest) => {
        if (quest.categoryId === undefined) quest.categoryId = null
      })
    })
    this.version(3).stores({
      quests: 'id, dueDate, completedAt, deletedAt, categoryId',
      questCategories: 'id, deletedAt',
      questSteps: 'id, questId, done, deletedAt',
      habits: 'id, deletedAt',
      focusSessions: 'id, startedAt, deletedAt',
      distractionNotes: 'id, sessionId, resolved, deletedAt',
      scheduleBlocks: 'id, date, category, deletedAt',
      rewards: 'id, deletedAt',
      events: 'id, at, type',
      settings: 'key',
      compassEntries: 'id, deletedAt',
      milestones: 'id, date, deletedAt',
      funTasks: 'id, deletedAt',
    })
    this.version(4).stores({
      quests: 'id, dueDate, completedAt, deletedAt, categoryId',
      questCategories: 'id, deletedAt',
      questSteps: 'id, questId, done, deletedAt',
      habits: 'id, deletedAt',
      focusSessions: 'id, startedAt, deletedAt',
      distractionNotes: 'id, sessionId, resolved, deletedAt',
      scheduleBlocks: 'id, date, category, deletedAt',
      rewards: 'id, deletedAt',
      events: 'id, at, type',
      settings: 'key',
      compassEntries: 'id, deletedAt',
      milestones: 'id, date, deletedAt',
      funTasks: 'id, deletedAt',
      weeklyGoals: 'id, deletedAt',
    })
    this.version(5).stores({
      quests: 'id, dueDate, completedAt, deletedAt, categoryId',
      questCategories: 'id, deletedAt',
      questSteps: 'id, questId, done, deletedAt',
      habits: 'id, deletedAt',
      focusSessions: 'id, startedAt, deletedAt',
      distractionNotes: 'id, sessionId, resolved, deletedAt',
      scheduleBlocks: 'id, date, category, deletedAt',
      rewards: 'id, deletedAt',
      events: 'id, at, type',
      settings: 'key',
      compassEntries: 'id, deletedAt',
      milestones: 'id, date, deletedAt',
      funTasks: 'id, deletedAt',
      weeklyGoals: 'id, deletedAt',
    }).upgrade(async (transaction) => {
      // Quest categories gain a stable display order; existing categories
      // keep their creation order.
      const categories = (await transaction.table('questCategories').toArray()) as QuestCategory[]
      categories
        .sort((a, b) => a.createdAt.localeCompare(b.createdAt))
        .forEach((category, index) => {
          void transaction.table('questCategories').update(category.id, { position: index })
        })
    })
  }
}

export const db = new LifeDashboardDb()
