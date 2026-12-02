import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { ScheduleBlock, ScheduleRepeat } from '@shared/types'
import { db } from '@/db/database'
import { appendEvent, createEntity, newId, notDeleted, softDelete, updateEntity } from '@/db/repo'
import { addDays } from '@/rules/dates'

export const useScheduleStore = defineStore('schedule', () => {
  const blocks = ref<ScheduleBlock[]>([])
  const loaded = ref(false)

  async function load(): Promise<void> {
    blocks.value = (await db.scheduleBlocks.toArray()).filter(notDeleted)
    loaded.value = true
  }

  async function refresh(): Promise<void> {
    await load()
  }

  function blocksForDate(date: string): ScheduleBlock[] {
    return blocks.value.filter((block) => block.date === date).sort((a, b) => a.start.localeCompare(b.start))
  }

  async function addBlock(input: {
    date: string
    start: string
    end: string
    category: ScheduleBlock['category']
    title: string | null
    tentative: boolean
    repeat: ScheduleRepeat
    color: string | null
  }): Promise<void> {
    await createEntity(db.scheduleBlocks, { ...input, done: false, repeatOf: null })
    await load()
  }

  async function updateBlock(id: string, patch: Partial<ScheduleBlock>): Promise<void> {
    await updateEntity(db.scheduleBlocks, id, patch)
    await load()
  }

  async function deleteBlock(id: string): Promise<void> {
    await softDelete(db.scheduleBlocks, id)
    await load()
  }

  /**
   * Creates the occurrences of repeating blocks inside the visible range.
   * Occurrences are real blocks (linked via repeatOf) so they can be edited
   * and deleted individually. Idempotent: existing occurrences are kept.
   */
  async function materializeRepeats(rangeStart: string, rangeEnd: string): Promise<void> {
    const origins = blocks.value.filter((block) => block.repeat !== 'none' && block.repeatOf === null)
    let created = false
    for (const origin of origins) {
      if (origin.date > rangeEnd) continue
      const step = origin.repeat === 'biweekly' ? 14 : 7
      for (let k = 1, date = addDays(origin.date, step); date <= rangeEnd; k++, date = addDays(origin.date, k * step)) {
        if (date < rangeStart) continue
        const exists = blocks.value.some((block) => block.repeatOf === origin.id && block.date === date)
        if (!exists) {
          await createEntity(db.scheduleBlocks, {
            date,
            start: origin.start,
            end: origin.end,
            category: origin.category,
            title: origin.title,
            tentative: false,
            done: false,
            repeat: 'none',
            color: origin.color,
            repeatOf: origin.id,
          })
          created = true
        }
      }
    }
    if (created) await load()
  }

  /**
   * Toggles the done state. Recovery and couple blocks earn a streak event
   * the first time they are completed; un-ticking never removes the event
   * (the log is append-only) and never repeats it.
   */
  async function toggleDone(block: ScheduleBlock): Promise<void> {
    const now = new Date().toISOString()
    const done = !block.done
    await updateEntity(db.scheduleBlocks, block.id, { done })
    if (done && (block.category === 'recovery' || block.category === 'couple')) {
      const alreadyCounted = await db.events
        .filter((event) => event.type === 'schedule_block_completed' && event.blockId === block.id)
        .first()
      if (alreadyCounted === undefined) {
        await appendEvent({ id: newId(), at: now, type: 'schedule_block_completed', blockId: block.id, category: block.category })
      }
    }
    await load()
  }

  const categories = computed(
    () =>
      [
        { id: 'uni', label: 'Uni' },
        { id: 'job', label: 'Job' },
        { id: 'study', label: 'Lernen' },
        { id: 'recovery', label: 'Erholung' },
        { id: 'couple', label: 'Zeit zu zweit' },
      ] as const,
  )

  return {
    blocks,
    loaded,
    load,
    refresh,
    blocksForDate,
    addBlock,
    updateBlock,
    deleteBlock,
    materializeRepeats,
    toggleDone,
    categories,
  }
})
