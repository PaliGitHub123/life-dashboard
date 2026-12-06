import { describe, expect, it } from 'vitest'
import { isCompletedQuestExpired, lastFourAmBoundary } from './questCleanup'

function localDate(iso: string): Date {
  return new Date(iso)
}

describe('lastFourAmBoundary', () => {
  it('is 4 AM today after 4 AM', () => {
    expect(lastFourAmBoundary(localDate('2026-01-15T10:00:00'))).toEqual(localDate('2026-01-15T04:00:00'))
  })

  it('is 4 AM yesterday before 4 AM', () => {
    expect(lastFourAmBoundary(localDate('2026-01-15T02:00:00'))).toEqual(localDate('2026-01-14T04:00:00'))
  })

  it('is exactly 4 AM at 4 AM', () => {
    expect(lastFourAmBoundary(localDate('2026-01-15T04:00:00'))).toEqual(localDate('2026-01-15T04:00:00'))
  })
})

describe('isCompletedQuestExpired', () => {
  const now = localDate('2026-01-15T10:00:00')

  it('expires a quest completed yesterday evening', () => {
    expect(isCompletedQuestExpired('2026-01-14T21:30:00', now)).toBe(true)
  })

  it('expires a quest completed days ago', () => {
    expect(isCompletedQuestExpired('2026-01-10T08:00:00', now)).toBe(true)
  })

  it('keeps a quest completed today after 4 AM', () => {
    expect(isCompletedQuestExpired('2026-01-15T05:00:00', now)).toBe(false)
  })

  it('keeps a quest completed today shortly before 4 AM while it is still night', () => {
    const beforeFour = localDate('2026-01-15T03:00:00')
    expect(isCompletedQuestExpired('2026-01-15T02:00:00', beforeFour)).toBe(false)
  })

  it('expires a quest completed shortly before 4 AM once the next morning has come', () => {
    const nextDay = localDate('2026-01-16T09:00:00')
    expect(isCompletedQuestExpired('2026-01-15T03:59:00', nextDay)).toBe(true)
  })
})
