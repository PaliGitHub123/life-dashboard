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

/** The shared prompts file, the default for web and iOS alike. */
export const DEFAULT_SPLIT_PROMPTS = prompts as SplitPrompts

/**
 * Merges a stored value over the defaults. Unknown or blank fields fall back
 * to the default text; the fixed structure (limits, result buttons) always
 * comes from the defaults.
 */
export function normalizeSplitPrompts(stored: unknown): SplitPrompts {
  const defaults = DEFAULT_SPLIT_PROMPTS
  if (typeof stored !== 'object' || stored === null) return { ...defaults }
  const raw = stored as Partial<SplitPrompts>

  const text = (value: unknown, fallback: string): string => {
    if (typeof value !== 'string') return fallback
    const trimmed = value.trim()
    return trimmed === '' ? fallback : trimmed
  }

  const suggestions =
    Array.isArray(raw.question1?.suggestions)
      ? [
          ...new Set(
            raw.question1.suggestions
              .filter((suggestion): suggestion is string => typeof suggestion === 'string')
              .map((suggestion) => suggestion.trim())
              .filter((suggestion) => suggestion !== ''),
          ),
        ]
      : [...defaults.question1.suggestions]

  return {
    question1: {
      text: text(raw.question1?.text, defaults.question1.text),
      suggestions: suggestions.length > 0 ? suggestions : [...defaults.question1.suggestions],
    },
    question2: {
      text: text(raw.question2?.text, defaults.question2.text),
      yes: text(raw.question2?.yes, defaults.question2.yes),
      smaller: text(raw.question2?.smaller, defaults.question2.smaller),
      smallerPrompt: text(raw.question2?.smallerPrompt, defaults.question2.smallerPrompt),
      maxSmaller: defaults.question2.maxSmaller,
    },
    question3: {
      text: text(raw.question3?.text, defaults.question3.text),
      skip: text(raw.question3?.skip, defaults.question3.skip),
      maxFollowUps: defaults.question3.maxFollowUps,
    },
    result: { ...defaults.result },
  }
}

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
    1 + DEFAULT_SPLIT_PROMPTS.question3.maxFollowUps,
  )
}

/** True while the "Noch kleiner" loop may ask "Was kommt davor?" again. */
export function canRefineFurther(refinementCount: number): boolean {
  return refinementCount < DEFAULT_SPLIT_PROMPTS.question2.maxSmaller
}
