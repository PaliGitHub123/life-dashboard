import { computed, ref, watch } from 'vue'
import { defineStore } from 'pinia'
import type { DistractionNote, FocusKind, FocusModeId, FocusSession } from '@shared/types'
import { db } from '@/db/database'
import { appendEvent, createEntity, newId, notDeleted, updateEntity } from '@/db/repo'
import { defaultConfig } from '@/rules/config'
import { DEFAULT_FOCUS_REMINDERS, normalizeFocusReminders } from '@/rules/focusReminders'
import { getSetting, setSetting } from '@/db/seed'
import { useProfileStore } from './profile'

/**
 * Focus timer based on timestamps: only the start time is stored, elapsed
 * time is computed from Date.now() so the timer stays correct after the
 * tab was in the background or the phone was locked.
 */
export const useFocusStore = defineStore('focus', () => {
  const profile = useProfileStore()
  const config = ref(defaultConfig)

  const session = ref<FocusSession | null>(null)
  const mode = ref<FocusModeId>(config.value.focus.defaultMode)
  const tick = ref(0)
  const notes = ref<DistractionNote[]>([])
  const reminders = ref<string[]>([...DEFAULT_FOCUS_REMINDERS])
  const startPromptOpen = ref(false)
  let interval: ReturnType<typeof setInterval> | null = null

  // --- break phase ---
  /** true while the focus round is over and the break popup is shown */
  const roundComplete = ref(false)
  /** ISO timestamp when the running break ends, null if no break is running */
  const breakEndsAt = ref<string | null>(null)
  /** true while the break-over popup is shown */
  const breakEnded = ref(false)

  const breakMinutes = computed(() => config.value.focus.modes[mode.value].break)
  const breakRemainingSeconds = computed(() => {
    if (breakEndsAt.value === null) return 0
    void tick.value
    return Math.max(0, Math.ceil((new Date(breakEndsAt.value).getTime() - Date.now()) / 1000))
  })

  async function load(): Promise<void> {
    notes.value = (await db.distractionNotes.toArray()).filter(notDeleted)
    await refreshReminders()
    const open = (await db.focusSessions.filter((s) => s.endedAt === null).toArray())[0]
    if (open !== undefined) {
      session.value = open
      startTicking()
    }
    // restore a break that survived a reload
    const stored = await getSetting<string | null>('focusBreakEnds')
    if (stored !== null && stored !== undefined) {
      breakEndsAt.value = stored
      if (breakRemainingSeconds.value === 0) {
        breakEndsAt.value = null
        breakEnded.value = true
        await setSetting('focusBreakEnds', null)
      } else {
        startTicking()
      }
    }
  }

  async function refreshReminders(): Promise<void> {
    const stored = await getSetting<unknown>('focusReminders')
    reminders.value = normalizeFocusReminders(stored)
    if (!Array.isArray(stored)) {
      await setSetting('focusReminders', [...reminders.value])
    }
  }

  async function saveReminders(value: string[]): Promise<void> {
    const normalized = normalizeFocusReminders(value)
    reminders.value = normalized
    await setSetting('focusReminders', normalized)
  }

  function startTicking(): void {
    if (interval === null) {
      interval = setInterval(() => {
        tick.value++
      }, 1000)
    }
  }

  function stopTicking(): void {
    if (interval !== null) {
      clearInterval(interval)
      interval = null
    }
  }

  // When the break is over, announce it.
  watch(breakRemainingSeconds, (remaining) => {
    if (breakEndsAt.value !== null && remaining === 0 && !breakEnded.value) {
      breakEndsAt.value = null
      breakEnded.value = true
      void setSetting('focusBreakEnds', null)
    }
  })

  async function start(): Promise<void> {
    if (session.value !== null) return
    const startedAt = new Date().toISOString()
    session.value = await createEntity(db.focusSessions, {
      startedAt,
      endedAt: null,
      kind: 'mini',
      minutes: 0,
      counted: false,
    })
    startPromptOpen.value = false
    breakEnded.value = false
    startTicking()
  }

  function requestStart(): void {
    if (session.value !== null) return
    breakEnded.value = false
    startPromptOpen.value = true
  }

  function dismissStartPrompt(): void {
    startPromptOpen.value = false
  }

  const elapsedSeconds = computed(() => {
    if (session.value === null) return 0
    void tick.value
    const started = new Date(session.value.startedAt).getTime()
    return Math.max(0, Math.floor((Date.now() - started) / 1000))
  })

  const roundMinutes = computed(() => config.value.focus.modes[mode.value].focus)
  const isRoundComplete = computed(() => elapsedSeconds.value >= roundMinutes.value * 60)
  /** Clock display: stops at the round target while the session keeps running. */
  const displaySeconds = computed(() => Math.min(elapsedSeconds.value, roundMinutes.value * 60))
  const isMiniReached = computed(
    () => elapsedSeconds.value >= config.value.focus.miniStartMinutes * 60,
  )

  // When the focus round is over, offer a break (once per round).
  watch(isRoundComplete, (complete) => {
    if (complete && session.value !== null) roundComplete.value = true
  })

  function formatElapsed(totalSeconds: number): string {
    const minutes = Math.floor(totalSeconds / 60)
    const seconds = totalSeconds % 60
    return `${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}`
  }

  /** Ends the session. 5 minutes already count ("Mini-Start"), no penalties. */
  async function finish(): Promise<void> {
    const active = session.value
    if (active === null) return
    stopTicking()
    const minutes = elapsedSeconds.value / 60
    const kind: FocusKind =
      isRoundComplete.value ? (mode.value === '15/5' ? 'round15' : 'round25') : 'mini'
    const counted = isMiniReached.value
    const endedAt = new Date().toISOString()
    await updateEntity(db.focusSessions, active.id, { endedAt, kind, minutes, counted })
    if (counted) {
      await appendEvent({ id: newId(), at: endedAt, type: 'focus_session_completed', sessionId: active.id, kind })
      await profile.refresh()
    }
    session.value = null
  }

  /** Ends the focus round and starts the break countdown. */
  async function startBreak(): Promise<void> {
    await finish()
    roundComplete.value = false
    breakEndsAt.value = new Date(Date.now() + breakMinutes.value * 60_000).toISOString()
    await setSetting('focusBreakEnds', breakEndsAt.value)
    startTicking()
  }

  /** Skips or cancels the running break. */
  async function skipBreak(): Promise<void> {
    breakEndsAt.value = null
    breakEnded.value = false
    await setSetting('focusBreakEnds', null)
    if (session.value === null) stopTicking()
  }

  /** Dismisses the break suggestion and keeps focusing. */
  function dismissRoundComplete(): void {
    roundComplete.value = false
  }

  /** Dismisses the break-over popup. */
  function dismissBreakEnded(): void {
    breakEnded.value = false
    if (session.value === null && breakEndsAt.value === null) stopTicking()
  }

  async function addNote(text: string): Promise<void> {
    await createEntity(db.distractionNotes, { sessionId: session.value?.id ?? null, text, resolved: false })
    notes.value = (await db.distractionNotes.toArray()).filter(notDeleted)
  }

  async function resolveNote(id: string): Promise<void> {
    await updateEntity(db.distractionNotes, id, { resolved: true })
    notes.value = (await db.distractionNotes.toArray()).filter(notDeleted)
  }

  const openNotes = computed(() => notes.value.filter((note) => !note.resolved))

  return {
    session,
    mode,
    tick,
    config,
    reminders,
    startPromptOpen,
    roundComplete,
    breakEndsAt,
    breakEnded,
    breakMinutes,
    breakRemainingSeconds,
    load,
    refreshReminders,
    saveReminders,
    start,
    requestStart,
    dismissStartPrompt,
    finish,
    startBreak,
    skipBreak,
    dismissRoundComplete,
    dismissBreakEnded,
    elapsedSeconds,
    displaySeconds,
    roundMinutes,
    isRoundComplete,
    isMiniReached,
    formatElapsed,
    addNote,
    resolveNote,
    openNotes,
  }
})
