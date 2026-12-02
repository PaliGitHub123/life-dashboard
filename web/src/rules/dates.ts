/** Date helpers for the rules. Pure and portable (no Vue/Dexie). */

/** Returns the local date key 'YYYY-MM-DD' for an ISO timestamp or Date. */
export function dateKey(value: string | Date): string {
  const date = typeof value === 'string' ? new Date(value) : value
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${year}-${month}-${day}`
}

/** Parses 'YYYY-MM-DD' into a local Date at midnight. */
export function parseDateKey(key: string): Date {
  const [year, month, day] = key.split('-').map(Number)
  return new Date(year, month - 1, day)
}

/** Shifts a date key by n days and returns the new key. */
export function addDays(key: string, n: number): string {
  const date = parseDateKey(key)
  date.setDate(date.getDate() + n)
  return dateKey(date)
}

/** Local weekday: 0 = Sunday .. 6 = Saturday. */
export function weekday(key: string): number {
  return parseDateKey(key).getDay()
}

/** ISO week identifier like '2025-W49'. */
export function isoWeekId(key: string): string {
  const date = parseDateKey(key)
  // Thursday determines the ISO week of the year.
  const thursday = new Date(date)
  thursday.setDate(date.getDate() - ((date.getDay() + 6) % 7) + 3)
  const januaryFirst = new Date(thursday.getFullYear(), 0, 1)
  const week = Math.ceil(((thursday.getTime() - januaryFirst.getTime()) / 86400000 + 1) / 7)
  return `${thursday.getFullYear()}-W${String(week).padStart(2, '0')}`
}

/** Monday of the ISO week containing the given date key. */
export function weekStart(key: string): string {
  const date = parseDateKey(key)
  const offset = (date.getDay() + 6) % 7
  return addDays(key, -offset)
}
