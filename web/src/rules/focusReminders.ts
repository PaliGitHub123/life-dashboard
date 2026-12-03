export const DEFAULT_FOCUS_REMINDERS = ['Kurz durchatmen']
export const MAX_FOCUS_REMINDERS = 6

export function normalizeFocusReminders(value: unknown): string[] {
  if (!Array.isArray(value)) return [...DEFAULT_FOCUS_REMINDERS]
  return value
    .filter((reminder): reminder is string => typeof reminder === 'string')
    .map((reminder) => reminder.trim().slice(0, 80))
    .filter((reminder) => reminder !== '')
    .slice(0, MAX_FOCUS_REMINDERS)
}
