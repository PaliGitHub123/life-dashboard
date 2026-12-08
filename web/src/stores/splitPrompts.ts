import { ref } from 'vue'
import { defineStore } from 'pinia'
import type { SplitPrompts } from '@/rules/questSplit'
import { DEFAULT_SPLIT_PROMPTS, normalizeSplitPrompts } from '@/rules/questSplit'
import { getSetting, setSetting } from '@/db/seed'

/**
 * Editable prompts for the "Kleiner machen" modal. Stored as a settings
 * entry, merged over the shared defaults from split-prompts.json.
 */
export const useSplitPromptsStore = defineStore('splitPrompts', () => {
  const prompts = ref<SplitPrompts>({ ...DEFAULT_SPLIT_PROMPTS })

  async function load(): Promise<void> {
    prompts.value = normalizeSplitPrompts(await getSetting<unknown>('splitPrompts'))
  }

  async function save(next: SplitPrompts): Promise<void> {
    prompts.value = next
    await setSetting('splitPrompts', next)
  }

  async function reset(): Promise<void> {
    prompts.value = { ...DEFAULT_SPLIT_PROMPTS }
    await setSetting('splitPrompts', null)
  }

  return { prompts, load, save, reset }
})
