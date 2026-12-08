import { describe, expect, it } from 'vitest'
import { canRefineFurther, DEFAULT_SPLIT_PROMPTS, normalizeSplitPrompts, splitSteps } from './questSplit'

describe('splitSteps', () => {
  it('puts the first step before the follow-ups', () => {
    expect(splitSteps('Dokument öffnen', ['Gliederung skizzieren', 'Quelle suchen'])).toEqual([
      'Dokument öffnen',
      'Gliederung skizzieren',
      'Quelle suchen',
    ])
  })

  it('drops empty follow-ups', () => {
    expect(splitSteps('Dokument öffnen', ['  ', 'Quelle suchen', ''])).toEqual([
      'Dokument öffnen',
      'Quelle suchen',
    ])
  })

  it('allows at most two follow-ups', () => {
    expect(
      splitSteps('Start', ['a', 'b', 'c', 'd']),
    ).toEqual(['Start', 'a', 'b'])
  })

  it('returns nothing without a first step', () => {
    expect(splitSteps('   ', ['a'])).toEqual([])
  })

  it('trims the steps', () => {
    expect(splitSteps('  Dokument öffnen  ', [' Quelle suchen '])).toEqual([
      'Dokument öffnen',
      'Quelle suchen',
    ])
  })
})

describe('canRefineFurther', () => {
  it('allows at most two refinements', () => {
    expect(canRefineFurther(0)).toBe(true)
    expect(canRefineFurther(1)).toBe(true)
    expect(canRefineFurther(2)).toBe(false)
  })
})

describe('DEFAULT_SPLIT_PROMPTS', () => {
  it('has the three questions and the result labels', () => {
    expect(DEFAULT_SPLIT_PROMPTS.question1.text).toBe('Was wäre der allererste Handgriff?')
    expect(DEFAULT_SPLIT_PROMPTS.question2.text).toBe('Dauert das weniger als 2 Minuten?')
    expect(DEFAULT_SPLIT_PROMPTS.question3.text).toBe('Was käme danach?')
    expect(DEFAULT_SPLIT_PROMPTS.result.start).toBe('5 Minuten starten')
    expect(DEFAULT_SPLIT_PROMPTS.question1.suggestions.length).toBeGreaterThan(0)
  })
})

describe('normalizeSplitPrompts', () => {
  it('returns the defaults without a stored value', () => {
    expect(normalizeSplitPrompts(undefined)).toEqual(DEFAULT_SPLIT_PROMPTS)
    expect(normalizeSplitPrompts(null)).toEqual(DEFAULT_SPLIT_PROMPTS)
  })

  it('merges edited texts over the defaults', () => {
    const result = normalizeSplitPrompts({
      question1: { text: 'Eigene Frage', suggestions: ['Eigener Vorschlag'] },
      question2: { text: 'Eigene Dauerfrage' },
      question3: { text: 'Eigene Danachfrage' },
    })
    expect(result.question1.text).toBe('Eigene Frage')
    expect(result.question1.suggestions).toEqual(['Eigener Vorschlag'])
    expect(result.question2.text).toBe('Eigene Dauerfrage')
    expect(result.question2.yes).toBe(DEFAULT_SPLIT_PROMPTS.question2.yes)
    expect(result.question3.text).toBe('Eigene Danachfrage')
    expect(result.question3.skip).toBe(DEFAULT_SPLIT_PROMPTS.question3.skip)
    expect(result.question2.maxSmaller).toBe(2)
    expect(result.question3.maxFollowUps).toBe(2)
    expect(result.result).toEqual(DEFAULT_SPLIT_PROMPTS.result)
  })

  it('falls back for blank texts and empty suggestions', () => {
    const result = normalizeSplitPrompts({
      question1: { text: '   ', suggestions: ['', '  '] },
      question2: { smallerPrompt: '' },
    })
    expect(result.question1.text).toBe(DEFAULT_SPLIT_PROMPTS.question1.text)
    expect(result.question1.suggestions).toEqual(DEFAULT_SPLIT_PROMPTS.question1.suggestions)
    expect(result.question2.smallerPrompt).toBe(DEFAULT_SPLIT_PROMPTS.question2.smallerPrompt)
  })

  it('drops duplicates and trims suggestions', () => {
    const result = normalizeSplitPrompts({
      question1: { suggestions: [' Datei öffnen ', 'Datei öffnen', ''] },
    })
    expect(result.question1.suggestions).toEqual(['Datei öffnen'])
  })
})
