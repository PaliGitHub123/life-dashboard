import prompts from '../../../shared/content/split-prompts.json'

/**
 * Rule for "Kleiner machen": turning a too-big quest into a tiny first step.
 * Pure and portable (no Vue/Dexie).
 */

export interface SplitPrompts {
  question1: { text: string; suggestions: string[] }
  question2: { text: string; yes: string; smaller: string; smallerPrompt: string; maxSmaller: number }
  question3: { text: string; skip: string; maxFollowUps: number }
  result: { title: string; start: string; done: string }
}

/** The shared prompts file, read by web and iOS alike. */
export const splitPrompts = prompts as SplitPrompts

/**
 * The steps a split produces: the (possibly refined) first step, then the
 * optional follow-ups. Empty or blank entries are dropped, follow-ups are
 * capped at question 3's maximum.
 */
export function splitSteps(firstStep: string, followUps: string[]): string[] {
  const trimmedFirst = firstStep.trim()
  if (trimmedFirst === '') return []
  return [trimmedFirst, ...followUps.map((step) => step.trim()).filter((step) => step !== '')].slice(
    0,
    1 + splitPrompts.question3.maxFollowUps,
  )
}

/** True while the "Noch kleiner" loop may ask "Was kommt davor?" again. */
export function canRefineFurther(refinementCount: number): boolean {
  return refinementCount < splitPrompts.question2.maxSmaller
}
