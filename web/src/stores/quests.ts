import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { Quest, QuestCategory, QuestSize } from '@shared/types'
import { db } from '@/db/database'
import { isCompletedQuestExpired } from '@/rules/questCleanup'
import { appendEvent, createEntity, newId, notDeleted, softDelete, updateEntity } from '@/db/repo'

export const useQuestsStore = defineStore('quests', () => {
  const quests = ref<Quest[]>([])
  const categories = ref<QuestCategory[]>([])
  const loaded = ref(false)

  /**
   * Soft-deletes completed quests whose next-day 4 AM deadline has passed.
   * The quest_completed events stay in the log, so XP and stats are unaffected.
   */
  async function deleteExpiredCompleted(): Promise<void> {
    const now = new Date()
    const stale = (await db.quests.toArray()).filter(
      (quest) => notDeleted(quest) && quest.completedAt !== null && isCompletedQuestExpired(quest.completedAt, now),
    )
    if (stale.length === 0) return
    await db.transaction('rw', [db.quests, db.questSteps], async () => {
      for (const quest of stale) {
        await softDelete(db.quests, quest.id)
        const stepIds = await db.questSteps.where('questId').equals(quest.id).primaryKeys()
        for (const id of stepIds) await softDelete(db.questSteps, String(id))
      }
    })
  }

  async function load(): Promise<void> {
    await deleteExpiredCompleted()
    quests.value = (await db.quests.toArray()).filter(notDeleted)
    categories.value = (await db.questCategories.toArray()).filter(notDeleted)
    loaded.value = true
  }

  const openQuests = computed(() =>
    quests.value
      .filter((quest) => quest.completedAt === null)
      .sort((a, b) => (a.dueDate ?? '9999').localeCompare(b.dueDate ?? '9999') || a.createdAt.localeCompare(b.createdAt)),
  )
  const completedQuests = computed(() =>
    quests.value.filter((quest) => quest.completedAt !== null).sort((a, b) => b.completedAt!.localeCompare(a.completedAt!)),
  )

  async function addQuest(input: {
    title: string
    size: QuestSize
    dueDate: string | null
    categoryId?: string | null
  }): Promise<Quest> {
    const quest = await createEntity(db.quests, {
      title: input.title,
      notes: null,
      size: input.size,
      dueDate: input.dueDate,
      categoryId: input.categoryId ?? null,
      completedAt: null,
    })
    await load()
    return quest
  }

  async function updateQuest(
    quest: Quest,
    input: { title: string; size: QuestSize; dueDate: string | null; categoryId?: string | null },
  ): Promise<void> {
    await updateEntity(db.quests, quest.id, {
      title: input.title,
      size: input.size,
      dueDate: input.dueDate,
      categoryId: input.categoryId === undefined ? (quest.categoryId ?? null) : input.categoryId,
    })
    await load()
  }

  async function addCategory(name: string): Promise<boolean> {
    const trimmed = name.trim()
    if (trimmed === '' || trimmed.length > 80) return false
    if (categories.value.some((category) => category.name.toLocaleLowerCase() === trimmed.toLocaleLowerCase())) {
      return false
    }
    await createEntity(db.questCategories, { name: trimmed })
    await load()
    return true
  }

  async function deleteCategory(category: QuestCategory): Promise<void> {
    await db.transaction('rw', [db.quests, db.questCategories], async () => {
      for (const quest of quests.value.filter((item) => item.categoryId === category.id)) {
        await updateEntity(db.quests, quest.id, { categoryId: null })
      }
      await softDelete(db.questCategories, category.id)
    })
    await load()
  }

  async function moveQuest(quest: Quest, categoryId: string | null): Promise<void> {
    if (categoryId !== null && !categories.value.some((category) => category.id === categoryId)) {
      throw new Error(`Quest category ${categoryId} does not exist`)
    }
    await updateEntity(db.quests, quest.id, { categoryId })
    await load()
  }

  async function deleteQuest(quest: Quest): Promise<void> {
    await softDelete(db.quests, quest.id)
    const stepIds = await db.questSteps.where('questId').equals(quest.id).primaryKeys()
    for (const id of stepIds) await softDelete(db.questSteps, String(id))
    await load()
  }

  async function completeQuest(quest: Quest): Promise<void> {
    const now = new Date().toISOString()
    await updateEntity(db.quests, quest.id, { completedAt: now })
    const alreadyCounted = await db.events
      .filter((event) => event.type === 'quest_completed' && event.questId === quest.id)
      .first()
    if (alreadyCounted === undefined) {
      await appendEvent({ id: newId(), at: now, type: 'quest_completed', questId: quest.id, size: quest.size })
    }
    await load()
  }

  async function reopenQuest(quest: Quest): Promise<void> {
    await updateEntity(db.quests, quest.id, { completedAt: null })
    await load()
  }

  return {
    quests,
    categories,
    loaded,
    load,
    openQuests,
    completedQuests,
    addQuest,
    updateQuest,
    addCategory,
    deleteCategory,
    moveQuest,
    deleteQuest,
    completeQuest,
    reopenQuest,
  }
})
