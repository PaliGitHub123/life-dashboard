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
    expect(migrated.schemaVersion).toBe(5)
    expect(migrated.questCategories).toEqual([])
    expect(migrated.compassEntries).toEqual([])
    expect(migrated.milestones).toEqual([])
    expect(migrated.funTasks).toEqual([])
    expect(migrated.quests[0].categoryId).toBeNull()
  })

  it('imports schema v3 compass entries without question fields and exports them in schema v4', async () => {
    const legacy = {
      schemaVersion: 3,
      exportedAt: '2026-12-04T10:00:00.000Z',
      config: defaultConfig,
      quests: [],
      questSteps: [],
      habits: [],
      focusSessions: [],
      distractionNotes: [],
      scheduleBlocks: [],
      rewards: [],
      events: [],
      compassEntries: [
        {
          id: 'legacy-entry',
          createdAt: '2026-12-04T10:00:00.000Z',
          updatedAt: '2026-12-04T10:00:00.000Z',
          deletedAt: null,
          whyStudy: 'Weil ich Dinge bauen will.',
          wantToReach: '',
          whatExcited: '',
        },
      ],
      milestones: [],
      funTasks: [],
    } as unknown as ExportFile

    await importData(legacy)
    const stored = await db.compassEntries.get('legacy-entry')
    expect(stored?.whyStudy).toBe('Weil ich Dinge bauen will.')
    expect(stored?.whyStudyQuestion).toBe('')

    const migrated = await exportData()
    expect(migrated.schemaVersion).toBe(5)
    expect(migrated.compassEntries?.[0]).toMatchObject({
      whyStudyQuestion: '',
      wantToReachQuestion: '',
      whatExcitedQuestion: '',
    })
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

  it('imports schema v4 quest categories without a position in file order', async () => {
    const legacy = {
      schemaVersion: 4,
      exportedAt: '2026-12-07T10:00:00.000Z',
      config: defaultConfig,
      quests: [],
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
      questCategories: [
        {
          id: 'legacy-uni',
          createdAt: '2026-12-07T09:00:00.000Z',
          updatedAt: '2026-12-07T09:00:00.000Z',
          deletedAt: null,
          name: 'Uni',
        },
        {
          id: 'legacy-arbeit',
          createdAt: '2026-12-07T09:01:00.000Z',
          updatedAt: '2026-12-07T09:01:00.000Z',
          deletedAt: null,
          name: 'Arbeit',
        },
      ],
    } as unknown as ExportFile

    await importData(legacy)
    expect(await db.questCategories.get('legacy-uni')).toMatchObject({ name: 'Uni', position: 0 })
    expect(await db.questCategories.get('legacy-arbeit')).toMatchObject({ name: 'Arbeit', position: 1 })

    const migrated = await exportData()
    expect(migrated.schemaVersion).toBe(5)
    expect(migrated.questCategories).toMatchObject([
      { id: 'legacy-uni', position: 0 },
      { id: 'legacy-arbeit', position: 1 },
    ])
  })
})
