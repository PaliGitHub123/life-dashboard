import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import type { DistractionNote, FocusKind, FocusModeId, FocusSession } from '@shared/types'
import { db } from '@/db/database'
import { appendEvent, createEntity, newId, notDeleted, updateEntity } from '@/db/repo'
import { defaultConfig } from '@/rules/config'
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
  let interval: ReturnType<typeof setInterval> | null = null

  async function load(): Promise<void> {
    notes.value = (await db.distractionNotes.toArray()).filter(notDeleted)
    const open = (await db.focusSessions.filter((s) => s.endedAt === null).toArray())[0]
    if (open !== undefined) {
      session.value = open
      startTicking()
    }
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
    startTicking()
  }

  const elapsedSeconds = computed(() => {
    if (session.value === null) return 0
    void tick.value
    const started = new Date(session.value.startedAt).getTime()
    return Math.max(0, Math.floor((Date.now() - started) / 1000))
  })

  const roundMinutes = computed(() => config.value.focus.modes[mode.value].focus)
  const isRoundComplete = computed(() => elapsedSeconds.value >= roundMinutes.value * 60)
  const isMiniReached = computed(
    () => elapsedSeconds.value >= config.value.focus.miniStartMinutes * 60,
  )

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
    load,
    start,
    finish,
    elapsedSeconds,
    roundMinutes,
    isRoundComplete,
    isMiniReached,
    formatElapsed,
    addNote,
    resolveNote,
    openNotes,
  }
})
