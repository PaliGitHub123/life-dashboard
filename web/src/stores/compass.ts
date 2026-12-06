import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { CompassEntry, FunTask, Milestone, MilestoneKind } from '@shared/types'
import { db } from '@/db/database'
import { createEntity, notDeleted, softDelete, updateEntity } from '@/db/repo'
import { useFocusStore } from './focus'

/** The three editable fields of the compass entry ("Mein Warum"). */
export type CompassField = 'whyStudy' | 'wantToReach' | 'whatExcited'

/** The question field that holds the custom wording for a why field. */
export type CompassQuestionField = `${CompassField}Question`

/** Default questions shown when no custom question is saved. */
export const DEFAULT_WHY_QUESTIONS: Record<CompassField, string> = {
  whyStudy: 'Warum mache ich xyz?',
  wantToReach: 'Was will ich damit erreichen?',
  whatExcited: 'Was hat mich früher daran begeistert?',
}

/**
 * The question shown for a why field: the saved custom question, or the
 * default when none (or only whitespace) is saved.
 */
export function whyQuestion(field: CompassField, entry: CompassEntry | null): string {
  const saved = entry?.[`${field}Question` as CompassQuestionField]?.trim() ?? ''
  return saved === '' ? DEFAULT_WHY_QUESTIONS[field] : saved
}

/**
 * The compass ("Mein Warum"): exactly one entry per person, milestones and
 * fun tasks as soft-deletable entities. The "Kleiner Neustart" action picks
 * a random fun task and starts a 15-minute focus round without obligation.
 */
export const useCompassStore = defineStore('compass', () => {
  const entry = ref<CompassEntry | null>(null)
  const milestones = ref<Milestone[]>([])
  const funTasks = ref<FunTask[]>([])
  const loaded = ref(false)

  async function load(): Promise<void> {
    entry.value = (await db.compassEntries.toArray()).filter(notDeleted)[0] ?? null
    milestones.value = (await db.milestones.toArray())
      .filter(notDeleted)
      .sort((a, b) => a.date.localeCompare(b.date) || a.createdAt.localeCompare(b.createdAt))
    funTasks.value = (await db.funTasks.toArray())
      .filter(notDeleted)
      .sort((a, b) => a.createdAt.localeCompare(b.createdAt))
    loaded.value = true
  }

  /** There is exactly one entry per person; it is created lazily on first save. */
  async function ensureEntry(): Promise<CompassEntry> {
    if (entry.value !== null) return entry.value
    entry.value = await createEntity(db.compassEntries, {
      whyStudy: '',
      wantToReach: '',
      whatExcited: '',
      whyStudyQuestion: '',
      wantToReachQuestion: '',
      whatExcitedQuestion: '',
    })
    return entry.value
  }

  /**
   * Saves a single field of the compass entry (answer or custom question) so
   * a later sync can merge field by field (newer change per field wins).
   */
  async function saveEntryField(field: CompassField | CompassQuestionField, text: string): Promise<void> {
    const current = await ensureEntry()
    await updateEntity(db.compassEntries, current.id, { [field]: text } as Partial<CompassEntry>)
    await load()
  }

  async function addMilestone(input: { title: string; date: string; kind: MilestoneKind }): Promise<Milestone> {
    const milestone = await createEntity(db.milestones, { ...input, doneAt: null })
    await load()
    return milestone
  }

  async function updateMilestone(
    milestone: Milestone,
    input: { title: string; date: string; kind: MilestoneKind },
  ): Promise<void> {
    await updateEntity(db.milestones, milestone.id, input)
    await load()
  }

  async function setMilestoneDone(milestone: Milestone, done: boolean): Promise<void> {
    await updateEntity(db.milestones, milestone.id, { doneAt: done ? new Date().toISOString() : null })
    await load()
  }

  async function deleteMilestone(milestone: Milestone): Promise<void> {
    await softDelete(db.milestones, milestone.id)
    await load()
  }

  async function addFunTask(title: string): Promise<FunTask> {
    const trimmed = title.trim()
    if (trimmed === '' || trimmed.length > 80) throw new Error('Fun task title must be 1-80 characters')
    const task = await createEntity(db.funTasks, { title: trimmed })
    await load()
    return task
  }

  async function updateFunTask(task: FunTask, title: string): Promise<void> {
    const trimmed = title.trim()
    if (trimmed === '' || trimmed.length > 80) throw new Error('Fun task title must be 1-80 characters')
    await updateEntity(db.funTasks, task.id, { title: trimmed })
    await load()
  }

  async function deleteFunTask(task: FunTask): Promise<void> {
    await softDelete(db.funTasks, task.id)
    await load()
  }

  /** The next open milestone in chronological order; done ones are skipped. */
  const nextMilestone = computed(() => milestones.value.find((milestone) => milestone.doneAt === null) ?? null)

  /**
   * "Kleiner Neustart": picks a random fun task and starts a 15-minute focus
   * round without obligation. Returns null when the list is empty so the
   * view can ask to create one first.
   */
  async function restart(): Promise<FunTask | null> {
    if (funTasks.value.length === 0) return null
    const task = funTasks.value[Math.floor(Math.random() * funTasks.value.length)]
    const focus = useFocusStore()
    focus.mode = '15/5'
    await focus.start()
    return task
  }

  return {
    entry,
    milestones,
    funTasks,
    loaded,
    load,
    saveEntryField,
    addMilestone,
    updateMilestone,
    setMilestoneDone,
    deleteMilestone,
    addFunTask,
    updateFunTask,
    deleteFunTask,
    nextMilestone,
    restart,
  }
})
