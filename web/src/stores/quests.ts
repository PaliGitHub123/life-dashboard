import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { Quest, QuestCategory, QuestSize, QuestStep } from '@shared/types'
import { db } from '@/db/database'
import { appendEvent, createEntity, newId, notDeleted, softDelete, updateEntity } from '@/db/repo'

export const useQuestsStore = defineStore('quests', () => {
  const quests = ref<Quest[]>([])
  const categories = ref<QuestCategory[]>([])
  const steps = ref<QuestStep[]>([])
  const loaded = ref(false)

  async function load(): Promise<void> {
    quests.value = (await db.quests.toArray()).filter(notDeleted)
    categories.value = (await db.questCategories.toArray()).filter(notDeleted)
    steps.value = (await db.questSteps.toArray()).filter(notDeleted)
    loaded.value = true
  }

  const openQuests = computed(() =>
    quests.value
      .filter((quest) => quest.completedAt === null)
      .sort((a, b) => (a.dueDate ?? '9999').localeCompare(b.dueDate ?? '9999') || a.createdAt.localeCompare(b.createdAt)),
  )
  const nextQuest = computed(() => openQuests.value[0] ?? null)
  const completedQuests = computed(() =>
    quests.value.filter((quest) => quest.completedAt !== null).sort((a, b) => b.completedAt!.localeCompare(a.completedAt!)),
  )

  function stepsFor(questId: string): QuestStep[] {
    return steps.value.filter((step) => step.questId === questId).sort((a, b) => a.position - b.position)
  }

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

  async function addStep(questId: string, title: string): Promise<void> {
    await createEntity(db.questSteps, { questId, title, done: false, position: stepsFor(questId).length })
    await load()
  }

  async function toggleStep(step: QuestStep): Promise<void> {
    await updateEntity(db.questSteps, step.id, { done: !step.done })
    await load()
  }

  async function deleteQuest(quest: Quest): Promise<void> {
    await softDelete(db.quests, quest.id)
    for (const step of stepsFor(quest.id)) await softDelete(db.questSteps, step.id)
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
    steps,
    loaded,
    load,
    openQuests,
    nextQuest,
    completedQuests,
    stepsFor,
    addQuest,
    updateQuest,
    addCategory,
    deleteCategory,
    moveQuest,
    addStep,
    toggleStep,
    deleteQuest,
    completeQuest,
    reopenQuest,
  }
})
