import { describe, expect, it } from 'vitest'
import { canRefineFurther, splitPrompts, splitSteps } from './questSplit'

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

describe('splitPrompts', () => {
  it('has the three questions and the result labels', () => {
    expect(splitPrompts.question1.text).toBe('Was wäre der allererste Handgriff?')
    expect(splitPrompts.question2.text).toBe('Dauert das weniger als 2 Minuten?')
    expect(splitPrompts.question3.text).toBe('Was käme danach?')
    expect(splitPrompts.result.start).toBe('5 Minuten starten')
    expect(splitPrompts.question1.suggestions.length).toBeGreaterThan(0)
  })
})
