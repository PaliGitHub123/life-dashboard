// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from 'vitest'
import 'fake-indexeddb/auto'
import { db } from '@/db/database'
import { defaultConfig } from '@/rules/config'
import type { ExportFile } from '@shared/types'
import { createPinia, setActivePinia } from 'pinia'
import { useQuestsStore } from '@/stores/quests'
import { exportData, importData } from './backup'

describe('backup schema migration', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('imports schema v1 quests without categories and exports them in schema v3', async () => {
    const legacy = {
      schemaVersion: 1,
      exportedAt: '2026-12-03T10:00:00.000Z',
      config: defaultConfig,
      quests: [
        {
          id: 'legacy-quest',
          createdAt: '2026-12-03T10:00:00.000Z',
          updatedAt: '2026-12-03T10:00:00.000Z',
          deletedAt: null,
          title: 'Alte Quest',
          notes: null,
          size: 'small',
          dueDate: null,
          completedAt: null,
        },
      ],
      questSteps: [],
      habits: [],
      focusSessions: [],
      distractionNotes: [],
      scheduleBlocks: [],
      rewards: [],
      events: [],
    } as unknown as ExportFile

    await importData(legacy)
    const importedQuest = await db.quests.get('legacy-quest')
    expect(importedQuest?.categoryId).toBeNull()

    const migrated = await exportData()
    expect(migrated.schemaVersion).toBe(3)
    expect(migrated.questCategories).toEqual([])
    expect(migrated.compassEntries).toEqual([])
    expect(migrated.milestones).toEqual([])
    expect(migrated.funTasks).toEqual([])
    expect(migrated.quests[0].categoryId).toBeNull()
  })

  it('imports iOS exports that omit null deletedAt fields as active records', async () => {
    const iosExport = {
      schemaVersion: 3,
      exportedAt: '2026-12-05T10:00:00.000Z',
      config: defaultConfig,
      quests: [
        {
          id: 'ios-quest',
          createdAt: '2026-12-05T09:00:00.000Z',
          updatedAt: '2026-12-05T09:00:00.000Z',
          title: 'Aus iOS importiert',
          size: 'small',
        },
      ],
      questCategories: [],
      questSteps: [],
      habits: [],
      focusSessions: [],
      distractionNotes: [],
      scheduleBlocks: [],
      rewards: [],
      events: [],
      compassEntries: [],
      milestones: [],
      funTasks: [],
      weeklyGoals: [],
    } as unknown as ExportFile

    await importData(iosExport)
    await useQuestsStore().load()

    expect(await db.quests.get('ios-quest')).toMatchObject({
      categoryId: null,
      deletedAt: null,
      dueDate: null,
      notes: null,
    })
    expect(useQuestsStore().openQuests.map((quest) => quest.id)).toContain('ios-quest')
  })
})
