/**
 * Domain model, versioned for export/import and the later iOS sync.
 * Shared between the web app and (later) the Swift port.
 */

export const SCHEMA_VERSION = 5

/** Every entity supports soft delete via deletedAt for the later sync. */
export interface BaseEntity {
  id: string
  createdAt: string
  updatedAt: string
  deletedAt: string | null
}

export type QuestSize = 'small' | 'medium' | 'large'

export interface Quest extends BaseEntity {
  title: string
  notes: string | null
  size: QuestSize
  categoryId: string | null
  /** YYYY-MM-DD or null */
  dueDate: string | null
  /** ISO timestamp once completed, null while open */
  completedAt: string | null
}

export interface QuestCategory extends BaseEntity {
  name: string
  /** stable display order, sync merge changes it per field */
  position: number
}

export interface QuestStep extends BaseEntity {
  questId: string
  title: string
  done: boolean
  position: number
}

export type HabitType = 'weekdays' | 'weeklyTarget'

export interface Habit extends BaseEntity {
  name: string
  type: HabitType
  /** 0 = Sunday .. 6 = Saturday, used when type is 'weekdays' */
  weekdays: number[]
  /** used when type is 'weeklyTarget', e.g. 4 of 7 */
  targetPerWeek: number
}

export type FocusKind = 'mini' | 'round15' | 'round25'

export interface FocusSession extends BaseEntity {
  startedAt: string
  endedAt: string | null
  kind: FocusKind
  minutes: number
  /** false while the session is below the 5-minute mini threshold */
  counted: boolean
}

export interface DistractionNote extends BaseEntity {
  sessionId: string | null
  text: string
  resolved: boolean
}

export type ScheduleCategory = 'uni' | 'job' | 'study' | 'recovery' | 'couple'

export type ScheduleRepeat = 'none' | 'weekly' | 'biweekly'

export interface ScheduleBlock extends BaseEntity {
  /** YYYY-MM-DD */
  date: string
  /** HH:MM */
  start: string
  /** HH:MM */
  end: string
  category: ScheduleCategory
  title: string | null
  /** suggestions (e.g. job shifts) that still need confirmation */
  tentative: boolean
  done: boolean
  /** how the event repeats every week */
  repeat: ScheduleRepeat
  /** id of the originating block if this is a generated occurrence */
  repeatOf: string | null
  /** custom color as hex, null = category color */
  color: string | null
  /**
   * Weekly goal this block counts towards when done, null = unlinked.
   * Absent in older rows/backups, meaning null.
   */
  goalId?: string | null
}

export interface Reward extends BaseEntity {
  name: string
  cost: number
  redeemedAt: string | null
}

/**
 * The compass ("Mein Warum"). Exactly one entry per person; each of the three
 * fields is editable on its own so a later field-level sync merge can pick
 * the newer change per field.
 *
 * The three question fields hold the custom wording of the questions above
 * each answer. An empty (or missing, for older exports) question means the
 * default question applies; defaults live in each app's UI layer.
 */
export interface CompassEntry extends BaseEntity {
  whyStudy: string
  wantToReach: string
  whatExcited: string
  whyStudyQuestion?: string
  wantToReachQuestion?: string
  whatExcitedQuestion?: string
}

export type MilestoneKind = 'semester' | 'exam' | 'job' | 'goal'

export interface Milestone extends BaseEntity {
  title: string
  /** YYYY-MM-DD */
  date: string
  kind: MilestoneKind
  /** ISO timestamp once reached, null before */
  doneAt: string | null
}

export interface FunTask extends BaseEntity {
  title: string
}

/**
 * A weekly goal. The progress is always derived from the event log for the
 * current ISO week; only the definition (title, counter, target) is stored.
 */
export type WeeklyGoalCounter =
  | 'focusRounds'
  | 'recoveryBlocks'
  | 'coupleBlocks'
  | 'questsCompleted'
  | 'linkedBlocks'

export interface WeeklyGoal extends BaseEntity {
  title: string
  counter: WeeklyGoalCounter
  /** how many count per week */
  target: number
  /**
   * Checkable goals are ticked off by hand instead of being counted from
   * the event log. Absent in older rows/backups, meaning false.
   */
  checkable?: boolean
  /** stable display order, sync merge changes it per field */
  position: number
}

/** Events are append-only; XP, coins and streaks are derived from them. */
export type AppEvent =
  | { id: string; at: string; type: 'focus_session_completed'; sessionId: string; kind: FocusKind }
  | { id: string; at: string; type: 'quest_completed'; questId: string; size: QuestSize }
  | { id: string; at: string; type: 'habit_checked'; habitId: string }
  | {
      id: string
      at: string
      type: 'schedule_block_completed'
      blockId: string
      category: ScheduleCategory
    }
  | {
      id: string
      at: string
      type: 'schedule_block_uncompleted'
      blockId: string
      category: ScheduleCategory
    }
  /** saves a broken streak; at most one per habit per ISO week */
  | { id: string; at: string; type: 'joker_used'; habitId: string }
  | { id: string; at: string; type: 'reward_redeemed'; rewardId: string; cost: number }
  /** "Kleiner machen": a quest was split into steps; no XP for splitting */
  | { id: string; at: string; type: 'quest_split'; questId: string; steps: number }

export type AppEventType = AppEvent['type']

export interface AppConfig {
  xp: {
    miniStart: number
    focusRound15: number
    focusRound25: number
    questSmall: number
    questMedium: number
    questLarge: number
    habitChecked: number
  }
  /** XP needed for one coin */
  xpPerCoin: number
  /** Level n needs levelBase * n * (n + 1) / 2 XP in total */
  levelBase: number
  weeklyGoals: {
    focusRounds: number
    recoveryBlocks: number
  }
  focus: {
    defaultMode: FocusModeId
    modes: Record<FocusModeId, { focus: number; break: number }>
    /** minutes below which nothing counts */
    miniStartMinutes: number
  }
}

export type FocusModeId = '15/5' | '25/5'

/** Export/backup format with explicit schemaVersion. */
export interface ExportFile {
  schemaVersion: number
  exportedAt: string
  config: AppConfig
  quests: Quest[]
  questSteps: QuestStep[]
  habits: Habit[]
  focusSessions: FocusSession[]
  distractionNotes: DistractionNote[]
  scheduleBlocks: ScheduleBlock[]
  rewards: Reward[]
  events: AppEvent[]
  /** Optional for compatibility with schema v1 backups created before routines existed. */
  focusReminders?: string[]
  /** Optional for schema v1 backups created before quest categories existed. */
  questCategories?: QuestCategory[]
  /** Optional for schema v1/v2 backups created before the compass existed. */
  compassEntries?: CompassEntry[]
  milestones?: Milestone[]
  funTasks?: FunTask[]
  /** Optional for backups created before weekly goals became editable. */
  weeklyGoals?: WeeklyGoal[]
}
