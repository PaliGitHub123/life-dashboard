import type { ExportFile } from '@shared/types'
import { db } from '@/db/database'
import { defaultConfig } from '@/rules/config'
import { DEFAULT_FOCUS_REMINDERS, normalizeFocusReminders } from '@/rules/focusReminders'
import { SCHEMA_VERSION } from '@shared/types'

/** Reads the whole database into the versioned export format. */
export async function exportData(): Promise<ExportFile> {
  const [quests, questCategories, questSteps, habits, focusSessions, distractionNotes, scheduleBlocks, rewards, events, compassEntries, milestones, funTasks, weeklyGoals, focusReminderSetting] =
    await Promise.all([
      db.quests.toArray(),
      db.questCategories.toArray(),
      db.questSteps.toArray(),
      db.habits.toArray(),
      db.focusSessions.toArray(),
      db.distractionNotes.toArray(),
      db.scheduleBlocks.toArray(),
      db.rewards.toArray(),
      db.events.toArray(),
      db.compassEntries.toArray(),
      db.milestones.toArray(),
      db.funTasks.toArray(),
      db.weeklyGoals.toArray(),
      db.settings.get('focusReminders'),
    ])
  return {
    schemaVersion: SCHEMA_VERSION,
    exportedAt: new Date().toISOString(),
    config: defaultConfig,
    quests: quests.map((quest) => ({ ...quest, categoryId: quest.categoryId ?? null })),
    questCategories: [...questCategories].sort(
      (a, b) => a.position - b.position || a.createdAt.localeCompare(b.createdAt),
    ),
    questSteps,
    habits,
    focusSessions,
    distractionNotes,
    scheduleBlocks,
    rewards,
    events,
    focusReminders: normalizeFocusReminders(focusReminderSetting?.value ?? DEFAULT_FOCUS_REMINDERS),
    compassEntries,
    milestones,
    funTasks,
    weeklyGoals,
  }
}

export interface ImportResult {
  counts: { quests: number; questCategories: number; questSteps: number; habits: number; focusSessions: number; distractionNotes: number; scheduleBlocks: number; rewards: number; events: number; compassEntries: number; milestones: number; funTasks: number; weeklyGoals: number }
}

/** Error thrown when a backup file does not match the expected schema version. */
export class SchemaMismatchError extends Error {
  public readonly expected = SCHEMA_VERSION

  constructor(public found: number) {
    super(`Unsupported schemaVersion: ${found}, expected ${SCHEMA_VERSION}`)
  }
}

function normalizeBaseEntity<T extends { deletedAt: string | null }>(entity: T): T {
  return { ...entity, deletedAt: entity.deletedAt ?? null }
}

function normalizeImportedData(file: ExportFile): ExportFile {
  return {
    ...file,
    quests: file.quests.map((quest) =>
      normalizeBaseEntity({
        ...quest,
        notes: quest.notes ?? null,
        categoryId: quest.categoryId ?? null,
        dueDate: quest.dueDate ?? null,
        completedAt: quest.completedAt ?? null,
      }),
    ),
    questCategories: (file.questCategories ?? []).map((category, index) =>
      normalizeBaseEntity({
        ...category,
        // v1-v4 backups have no display order; creation order applies.
        position: category.position ?? index,
      }),
    ),
    questSteps: file.questSteps.map(normalizeBaseEntity),
    habits: file.habits.map(normalizeBaseEntity),
    focusSessions: file.focusSessions.map((session) =>
      normalizeBaseEntity({ ...session, endedAt: session.endedAt ?? null }),
    ),
    distractionNotes: file.distractionNotes.map((note) =>
      normalizeBaseEntity({ ...note, sessionId: note.sessionId ?? null }),
    ),
    scheduleBlocks: file.scheduleBlocks.map((block) =>
      normalizeBaseEntity({
        ...block,
        title: block.title ?? null,
        repeatOf: block.repeatOf ?? null,
        color: block.color ?? null,
        goalId: block.goalId ?? null,
      }),
    ),
    rewards: file.rewards.map((reward) =>
      normalizeBaseEntity({ ...reward, redeemedAt: reward.redeemedAt ?? null }),
    ),
    compassEntries: (file.compassEntries ?? []).map((entry) =>
      normalizeBaseEntity({
        ...entry,
        whyStudyQuestion: entry.whyStudyQuestion ?? '',
        wantToReachQuestion: entry.wantToReachQuestion ?? '',
        whatExcitedQuestion: entry.whatExcitedQuestion ?? '',
      }),
    ),
    milestones: (file.milestones ?? []).map((milestone) =>
      normalizeBaseEntity({ ...milestone, doneAt: milestone.doneAt ?? null }),
    ),
    funTasks: (file.funTasks ?? []).map(normalizeBaseEntity),
    weeklyGoals: (file.weeklyGoals ?? []).map((goal) =>
      normalizeBaseEntity({
        ...goal,
        // Older backups have no checkable flag; goals counted from events.
        checkable: goal.checkable ?? false,
      }),
    ),
  }
}

/**
 * Replaces the whole database with an imported backup.
 * The caller must confirm the destructive replacement.
 */
export async function importData(file: ExportFile): Promise<ImportResult> {
  // Older versions stay importable: v1 predates the compass, v3 predates the
  // editable compass questions (the iOS app exported v3), v4 predates quest
  // category positions.
  if (file.schemaVersion !== 1 && file.schemaVersion !== 2 && file.schemaVersion !== 3 && file.schemaVersion !== 4 && file.schemaVersion !== SCHEMA_VERSION) {
    throw new SchemaMismatchError(file.schemaVersion)
  }
  const imported = normalizeImportedData(file)
  await db.transaction(
    'rw',
    [db.quests, db.questCategories, db.questSteps, db.habits, db.focusSessions, db.distractionNotes, db.scheduleBlocks, db.rewards, db.events, db.settings, db.compassEntries, db.milestones, db.funTasks, db.weeklyGoals],
    async () => {
      await Promise.all([
        db.quests.clear(),
        db.questCategories.clear(),
        db.questSteps.clear(),
        db.habits.clear(),
        db.focusSessions.clear(),
        db.distractionNotes.clear(),
        db.scheduleBlocks.clear(),
        db.rewards.clear(),
        db.events.clear(),
        db.compassEntries.clear(),
        db.milestones.clear(),
        db.funTasks.clear(),
        db.weeklyGoals.clear(),
      ])
      await Promise.all([
        db.quests.bulkPut(imported.quests),
        db.questCategories.bulkPut(imported.questCategories ?? []),
        db.questSteps.bulkPut(imported.questSteps),
        db.habits.bulkPut(imported.habits),
        db.focusSessions.bulkPut(imported.focusSessions),
        db.distractionNotes.bulkPut(imported.distractionNotes),
        db.scheduleBlocks.bulkPut(imported.scheduleBlocks),
        db.rewards.bulkPut(imported.rewards),
        db.events.bulkPut(imported.events),
        db.settings.put({
          key: 'focusReminders',
          value: normalizeFocusReminders(file.focusReminders),
        }),
        db.compassEntries.bulkPut(imported.compassEntries ?? []),
        db.milestones.bulkPut(imported.milestones ?? []),
        db.funTasks.bulkPut(imported.funTasks ?? []),
        db.weeklyGoals.bulkPut(imported.weeklyGoals ?? []),
      ])
    },
  )
  return {
    counts: {
      quests: file.quests.length,
      questCategories: file.questCategories?.length ?? 0,
      questSteps: file.questSteps.length,
      habits: file.habits.length,
      focusSessions: file.focusSessions.length,
      distractionNotes: file.distractionNotes.length,
      scheduleBlocks: file.scheduleBlocks.length,
      rewards: file.rewards.length,
      events: file.events.length,
      compassEntries: file.compassEntries?.length ?? 0,
      milestones: file.milestones?.length ?? 0,
      funTasks: file.funTasks?.length ?? 0,
      weeklyGoals: file.weeklyGoals?.length ?? 0,
    },
  }
}
