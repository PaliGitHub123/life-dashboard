<script setup lang="ts">
import { onMounted, ref } from 'vue'
import type { Habit } from '@shared/types'
import type { SplitPrompts } from '@/rules/questSplit'
import { DEFAULT_SPLIT_PROMPTS } from '@/rules/questSplit'
import { useProfileStore } from '@/stores/profile'
import { useFocusStore } from '@/stores/focus'
import { useHabitsStore } from '@/stores/habits'
import { useQuestsStore } from '@/stores/quests'
import { useScheduleStore } from '@/stores/schedule'
import { useCompassStore } from '@/stores/compass'
import { useSplitPromptsStore } from '@/stores/splitPrompts'
import { db } from '@/db/database'
import { exportData, importData, SchemaMismatchError } from '@/services/backup'
import { getSetting, setSetting } from '@/db/seed'
import { MAX_FOCUS_REMINDERS } from '@/rules/focusReminders'
import { SCHEMA_VERSION } from '@shared/types'
import FeatureTour from '@/components/FeatureTour.vue'
import PencilIcon from '@/components/PencilIcon.vue'
import HabitEditModal from '@/components/HabitEditModal.vue'
import { PROFILE_TOUR_STEPS } from '@/config/tour'

const profile = useProfileStore()
const focus = useFocusStore()
const habits = useHabitsStore()
const questsStore = useQuestsStore()
const scheduleStore = useScheduleStore()
const compassStore = useCompassStore()
const splitPromptsStore = useSplitPromptsStore()

// --- guided tour ("?" button) ---
const tourOpen = ref(false)

onMounted(() => {
  void profile.refresh()
  void habits.load()
  void splitPromptsStore.load()
  void loadCompassHint()
})

// --- Kompass ---
const compassHintVisible = ref(false)

async function loadCompassHint(): Promise<void> {
  compassHintVisible.value = (await getSetting('compassHintSeen')) !== true
}

async function dismissCompassHint(): Promise<void> {
  compassHintVisible.value = false
  await setSetting('compassHintSeen', true)
}

// --- Kleiner machen: Prompts bearbeiten ---
const splitDraft = ref<SplitPrompts>({ ...DEFAULT_SPLIT_PROMPTS })
const newSuggestion = ref('')
const splitSaved = ref(false)

function refreshSplitDraft(): void {
  splitDraft.value = JSON.parse(JSON.stringify(splitPromptsStore.prompts)) as SplitPrompts
}

async function saveSplitPrompts(): Promise<void> {
  const next = JSON.parse(JSON.stringify(splitDraft.value)) as SplitPrompts
  next.question1.suggestions = next.question1.suggestions
    .map((suggestion) => suggestion.trim())
    .filter((suggestion) => suggestion !== '')
  if (next.question1.suggestions.length === 0) {
    next.question1.suggestions = [...DEFAULT_SPLIT_PROMPTS.question1.suggestions]
  }
  await splitPromptsStore.save(next)
  refreshSplitDraft()
  splitSaved.value = true
  window.setTimeout(() => {
    splitSaved.value = false
  }, 2000)
}

async function resetSplitPrompts(): Promise<void> {
  await splitPromptsStore.reset()
  refreshSplitDraft()
}

function addSuggestion(): void {
  const text = newSuggestion.value.trim()
  if (text === '') return
  splitDraft.value.question1.suggestions = [...splitDraft.value.question1.suggestions, text]
  newSuggestion.value = ''
}

function removeSuggestion(index: number): void {
  splitDraft.value.question1.suggestions = splitDraft.value.question1.suggestions.filter(
    (_, suggestionIndex) => suggestionIndex !== index,
  )
}

// --- Habits ---
const habitName = ref('')
const habitType = ref<Habit['type']>('weekdays')
const habitWeekdays = ref<number[]>([1, 3, 5])
const habitTarget = ref(4)
const newReminder = ref('')

const editingHabit = ref<Habit | null>(null)

async function saveHabit(input: {
  name: string
  type: Habit['type']
  weekdays: number[]
  targetPerWeek: number
}): Promise<void> {
  if (editingHabit.value === null) return
  await habits.updateHabit(editingHabit.value, input)
  editingHabit.value = null
}

// Display order Monday first; stored value is 0=Sunday..6=Saturday.
const weekdayChoices = [
  { label: 'Mo', value: 1 },
  { label: 'Di', value: 2 },
  { label: 'Mi', value: 3 },
  { label: 'Do', value: 4 },
  { label: 'Fr', value: 5 },
  { label: 'Sa', value: 6 },
  { label: 'So', value: 0 },
]

function toggleWeekday(day: number): void {
  const next = new Set(habitWeekdays.value)
  if (next.has(day)) next.delete(day)
  else next.add(day)
  habitWeekdays.value = [...next]
}

const ALL_WEEKDAYS = [1, 2, 3, 4, 5, 6, 0]

function toggleAllWeekdays(): void {
  habitWeekdays.value = habitWeekdays.value.length === 7 ? [] : [...ALL_WEEKDAYS]
}

async function addHabit(): Promise<void> {
  const name = habitName.value.trim()
  if (name === '') return
  await habits.addHabit({
    name,
    type: habitType.value,
    weekdays: habitType.value === 'weekdays' ? habitWeekdays.value : [],
    targetPerWeek: habitType.value === 'weeklyTarget' ? habitTarget.value : 0,
  })
  habitName.value = ''
}

async function deleteHabit(habit: Habit): Promise<void> {
  await habits.deleteHabit(habit)
}

// --- Habits umsortieren (wie die Quest-Kategorien per Drag & Drop) ---
const draggedHabitId = ref<string | null>(null)

function startDraggingHabit(habit: Habit, event: DragEvent): void {
  draggedHabitId.value = habit.id
  if (event.dataTransfer !== null && event.dataTransfer !== undefined) {
    event.dataTransfer.effectAllowed = 'move'
    event.dataTransfer.setData('text/plain', `habit:${habit.id}`)
  }
}

async function dropHabitOn(target: Habit, event: DragEvent): Promise<void> {
  const data = event.dataTransfer?.getData('text/plain') ?? ''
  const draggedId = data.startsWith('habit:') ? data.slice('habit:'.length) : draggedHabitId.value
  draggedHabitId.value = null
  if (draggedId === null || draggedId === '' || draggedId === target.id) return
  const toIndex = habits.habits.findIndex((habit) => habit.id === target.id)
  if (toIndex === -1) return
  await habits.moveHabit(draggedId, toIndex)
}

async function updateReminder(index: number, event: Event): Promise<void> {
  const target = event.target
  if (!(target instanceof HTMLInputElement)) return
  const reminders = [...focus.reminders]
  reminders[index] = target.value
  await focus.saveReminders(reminders)
}

async function addReminder(): Promise<void> {
  const reminder = newReminder.value.trim()
  if (reminder === '' || focus.reminders.length >= MAX_FOCUS_REMINDERS) return
  await focus.saveReminders([...focus.reminders, reminder])
  newReminder.value = ''
}

async function deleteReminder(index: number): Promise<void> {
  await focus.saveReminders(focus.reminders.filter((_, reminderIndex) => reminderIndex !== index))
}

// --- Backup ---
const backupMessage = ref('')

async function downloadBackup(): Promise<void> {
  const data = await exportData()
  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const anchor = document.createElement('a')
  anchor.href = url
  anchor.download = `life-dashboard-backup-${new Date().toISOString().slice(0, 10)}.json`
  anchor.click()
  URL.revokeObjectURL(url)
  backupMessage.value = 'Backup exportiert.'
}

const importInput = ref<HTMLInputElement | null>(null)

async function onImportFile(event: Event): Promise<void> {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (file === undefined) return
  if (!window.confirm('Import ersetzt alle aktuellen Daten. Weiter?')) {
    input.value = ''
    return
  }
  try {
    const parsed: unknown = JSON.parse(await file.text())
    const result = await importData(parsed as Parameters<typeof importData>[0])
    await profile.refresh()
    await habits.load()
    await questsStore.load()
    await scheduleStore.load()
    await compassStore.load()
    await focus.refreshReminders()
    await splitPromptsStore.load()
    refreshSplitDraft()
    backupMessage.value = `Import OK: ${result.counts.events} Ereignisse, ${result.counts.quests} Quests.`
  } catch (error) {
    if (error instanceof SchemaMismatchError) {
      backupMessage.value = `Falsche Schema-Version: ${error.found} (erwartet ${SCHEMA_VERSION}).`
    } else {
      backupMessage.value = 'Import fehlgeschlagen: ungültige Datei.'
    }
  }
  input.value = ''
}
</script>

<template>
  <HabitEditModal
    v-if="editingHabit"
    :habit="editingHabit"
    @save="saveHabit"
    @close="editingHabit = null"
  />
  <FeatureTour v-if="tourOpen" :steps="PROFILE_TOUR_STEPS" @close="tourOpen = false" />
  <div class="page-head">
    <h1>Profil</h1>
    <button
      class="page-help"
      aria-label="Hilfe: Rundgang starten"
      title="Rundgang starten"
      @click="tourOpen = true"
    >
      ?
    </button>
  </div>

  <section class="section" aria-label="Mein Kompass">
    <details class="profile-fold">
      <summary>
        <h2>Mein Kompass</h2>
      </summary>
      <div v-if="compassHintVisible" class="compass-hint">
        <p>Schreib dein Warum auf, solange du motiviert bist.</p>
        <button class="button button--ghost" @click="dismissCompassHint">Verstanden</button>
      </div>
      <RouterLink class="compass-entry" to="/compass">
        <span>Kompass</span>
        <span class="faint compass-entry__detail">Mein Warum, Zwischenziele, kleiner Neustart</span>
      </RouterLink>
      <RouterLink class="button compass-lost-button" to="/compass/lost">Ich habe den Faden verloren</RouterLink>
    </details>
  </section>

  <section class="section" aria-label="Kleiner machen anpassen">
    <details class="profile-fold">
      <summary>
        <h2>Kleiner machen</h2>
      </summary>
      <p class="muted split-hint">
        Die Fragen und Vorschläge im „Kleiner machen“-Dialog kannst du hier anpassen.
      </p>
    <label class="split-field">
      <span class="split-field__label">Frage 1</span>
      <input v-model="splitDraft.question1.text" type="text" aria-label="Text der ersten Frage" />
    </label>
    <p class="split-field__label">Vorschläge zur ersten Frage</p>
    <ul class="split-suggestions">
      <li v-for="(suggestion, index) in splitDraft.question1.suggestions" :key="`${suggestion}-${index}`" class="split-suggestion">
        <input
          v-model="splitDraft.question1.suggestions[index]"
          type="text"
          :aria-label="`Vorschlag ${index + 1}`"
        />
        <button
          class="icon-button"
          :aria-label="`Vorschlag entfernen: ${suggestion}`"
          title="Vorschlag entfernen"
          @click="removeSuggestion(index)"
        >
          ×
        </button>
      </li>
    </ul>
    <form class="split-add" @submit.prevent="addSuggestion">
      <input v-model="newSuggestion" type="text" placeholder="Neuer Vorschlag" aria-label="Neuer Vorschlag" />
      <button type="submit" class="button">Hinzufügen</button>
    </form>
    <label class="split-field">
      <span class="split-field__label">Frage 2 (Dauer)</span>
      <input v-model="splitDraft.question2.text" type="text" aria-label="Text der zweiten Frage" />
    </label>
    <label class="split-field">
      <span class="split-field__label">Antwort „Ja“</span>
      <input v-model="splitDraft.question2.yes" type="text" aria-label="Text des Ja-Buttons" />
    </label>
    <label class="split-field">
      <span class="split-field__label">Button „Noch kleiner“</span>
      <input v-model="splitDraft.question2.smaller" type="text" aria-label="Text des Noch-kleiner-Buttons" />
    </label>
    <label class="split-field">
      <span class="split-field__label">Nachfrage „Noch kleiner“</span>
      <input v-model="splitDraft.question2.smallerPrompt" type="text" aria-label="Nachfragetext bei Noch kleiner" />
    </label>
    <label class="split-field">
      <span class="split-field__label">Frage 3 (danach)</span>
      <input v-model="splitDraft.question3.text" type="text" aria-label="Text der dritten Frage" />
    </label>
    <label class="split-field">
      <span class="split-field__label">Button „Überspringen“</span>
      <input v-model="splitDraft.question3.skip" type="text" aria-label="Text des Überspringen-Buttons" />
    </label>
    <div class="split-actions">
      <button type="button" class="button button--primary" @click="saveSplitPrompts">Speichern</button>
      <button type="button" class="button button--ghost" @click="resetSplitPrompts">Zurücksetzen</button>
      <span v-if="splitSaved" class="faint" role="status">Gespeichert.</span>
    </div>
    </details>
  </section>

  <section id="habits" class="section" aria-label="Habits verwalten">
    <details class="profile-fold">
      <summary>
        <h2>Habits</h2>
      </summary>
    <ul class="habit-list">
      <li
        v-for="habit in habits.habits"
        :key="habit.id"
        class="habit"
        :class="{ 'habit--drag-over': draggedHabitId !== null && draggedHabitId !== habit.id }"
        draggable="true"
        @dragstart="startDraggingHabit(habit, $event)"
        @dragend="draggedHabitId = null"
        @dragover.prevent
        @drop.prevent="dropHabitOn(habit, $event)"
      >
        <span class="habit__name">
          {{ habit.name }}
          <span class="faint habit__detail">
            {{ habit.type === 'weekdays' ? habit.weekdays.map(habits.weekdayLabel).join(' ') : `${habit.targetPerWeek} von 7` }}
            · {{ habits.streakFor(habit) }} Tage
          </span>
        </span>
        <button
          class="icon-button"
          :aria-label="`Habit bearbeiten: ${habit.name}`"
          title="Habit bearbeiten"
          @click="editingHabit = habit"
        >
          <PencilIcon />
        </button>
        <button class="button button--ghost" :aria-label="`Habit löschen: ${habit.name}`" @click="deleteHabit(habit)">
          ×
        </button>
      </li>
    </ul>
    <form class="habit-form" @submit.prevent="addHabit">
      <input v-model="habitName" type="text" placeholder="Neues Habit, z. B. Bewegung" aria-label="Habit-Name" />
      <div class="habit-form__row">
        <label class="habit-form__radio">
          <input v-model="habitType" type="radio" value="weekdays" name="habit-type" />
          <span>Feste Tage</span>
        </label>
        <label class="habit-form__radio">
          <input v-model="habitType" type="radio" value="weeklyTarget" name="habit-type" />
          <span>Wochenziel</span>
        </label>
      </div>
      <div v-if="habitType === 'weekdays'" class="habit-form__row weekday-row">
        <button
          type="button"
          class="button weekday-chip"
          :class="{ 'weekday-chip--active': habitWeekdays.length === 7 }"
          aria-label="Alle Wochentage auswählen"
          @click="toggleAllWeekdays"
        >
          {{ habitWeekdays.length === 7 ? 'Keine' : 'Alle' }}
        </button>
        <button
          v-for="day in weekdayChoices"
          :key="day.value"
          type="button"
          class="button weekday-chip"
          :class="{ 'weekday-chip--active': habitWeekdays.includes(day.value) }"
          :aria-pressed="habitWeekdays.includes(day.value)"
          @click="toggleWeekday(day.value)"
        >
          {{ day.label }}
        </button>
      </div>
      <div v-else class="habit-form__row">
        <label class="muted habit-form__target-label">
          Ziel pro Woche:
          <input v-model.number="habitTarget" type="number" min="1" max="7" class="habit-form__target num" />
        </label>
      </div>
      <button type="submit" class="button button--primary">Habit anlegen</button>
    </form>
    </details>
  </section>

  <section class="section" aria-label="Fokus-Erinnerungen bearbeiten">
    <details class="profile-fold">
      <summary>
        <h2>Fokus-Routine</h2>
      </summary>
    <p class="faint reminder-hint">Diese Checkboxen erscheinen vor jeder Fokusrunde.</p>
    <ul class="reminder-list">
      <li v-for="(reminder, index) in focus.reminders" :key="index" class="reminder">
        <input
          :value="reminder"
          type="text"
          maxlength="80"
          :aria-label="`Fokus-Erinnerung ${index + 1}`"
          @change="updateReminder(index, $event)"
        />
        <button
          class="button button--ghost"
          :aria-label="`Fokus-Erinnerung löschen: ${reminder}`"
          @click="deleteReminder(index)"
        >
          ×
        </button>
      </li>
    </ul>
    <form v-if="focus.reminders.length < MAX_FOCUS_REMINDERS" class="reminder-form" @submit.prevent="addReminder">
      <input
        v-model="newReminder"
        type="text"
        maxlength="80"
        placeholder="Neue Erinnerung"
        aria-label="Neue Fokus-Erinnerung"
      />
      <button type="submit" class="button" :disabled="newReminder.trim() === ''">Hinzufügen</button>
    </form>
    <p class="faint reminder-hint">{{ focus.reminders.length }}/{{ MAX_FOCUS_REMINDERS }} Erinnerungen</p>
    </details>
  </section>

  <section class="section" aria-label="Backup">
    <details class="profile-fold">
      <summary>
        <h2>Backup</h2>
      </summary>
    <p class="faint backup-hint">
      Export sichert alle Daten inklusive Ereignis-Log (Schema-Version 3). Import ersetzt die
      aktuellen Daten.
    </p>
    <div class="backup-actions">
      <button class="button" @click="downloadBackup">Export</button>
      <button class="button" @click="importInput?.click()">Import</button>
      <input ref="importInput" type="file" accept="application/json" class="visually-hidden" @change="onImportFile" />
    </div>
    <p v-if="backupMessage !== ''" class="backup-message muted">{{ backupMessage }}</p>
    </details>
  </section>
</template>

<style scoped>
.compass-hint {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  margin-bottom: var(--space-3);
}

.compass-lost-button {
  align-self: flex-start;
  color: var(--ink-2);
  margin-top: var(--space-3);
}

.compass-entry {
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 2px;
  min-height: 44px;
  text-decoration: none;
}

.compass-entry__detail {
  font-size: var(--font-size-sm);
}

.profile-fold > summary {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-2);
  min-height: 44px;
  list-style: none;
  cursor: pointer;
}

.profile-fold > summary::-webkit-details-marker {
  display: none;
}

.profile-fold > summary h2 {
  margin-bottom: 0;
}

.profile-fold > summary::after {
  content: '+';
  color: var(--ink-2);
  font-size: var(--font-size-lg);
  font-weight: 600;
}

.profile-fold[open] > summary::after {
  content: '−';
}

.profile-fold[open] > summary {
  margin-bottom: var(--space-3);
}

.split-hint {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-3);
}

.split-field {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  margin-bottom: var(--space-3);
}

.split-field__label {
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}

.split-field input {
  width: 100%;
}

.split-suggestions {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  margin: 0 0 var(--space-2);
  padding: 0;
  list-style: none;
}

.split-suggestion {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}

.split-suggestion input {
  flex: 1;
  min-width: 0;
}

.split-suggestion .icon-button {
  flex: 0 0 40px;
  width: 40px;
  height: 40px;
}

.split-add {
  display: flex;
  gap: var(--space-2);
  margin-bottom: var(--space-3);
}

.split-add input {
  flex: 1;
  min-width: 0;
}

.split-actions {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}

.habit-list,
.reminder-list {
  display: flex;
  flex-direction: column;
  margin-bottom: var(--space-3);
}

.habit,
.reminder {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.habit:last-child,
.reminder:last-child {
  border-bottom: none;
}

.habit--drag-over {
  border-bottom-style: dashed;
  border-bottom-color: var(--ink-3);
}

.habit-form,
.reminder-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

.habit__name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.habit__detail {
  font-size: var(--font-size-sm);
}

.icon-button {
  display: grid;
  place-items: center;
  flex: 0 0 44px;
  width: 44px;
  height: 44px;
  padding: 0;
  border: 0;
  border-radius: var(--radius);
  background: transparent;
  color: var(--ink-2);
  cursor: pointer;
}

.icon-button:hover {
  background: rgba(19, 19, 17, 0.06);
  color: var(--red);
}

.icon-button:focus-visible {
  outline: 2px solid var(--red);
  outline-offset: 2px;
}

.habit-form__row {
  display: flex;
  gap: var(--space-2);
  flex-wrap: wrap;
  align-items: center;
}

.habit-form__radio {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  color: var(--ink-2);
  min-height: 44px;
}

.habit-form__radio input {
  width: 18px;
  height: 18px;
}

.weekday-row {
  display: grid;
  grid-template-columns: repeat(8, minmax(0, 1fr));
  flex-wrap: nowrap;
}

.weekday-row .button {
  min-height: 40px;
  padding: 0 2px;
  font-size: 13px;
  white-space: nowrap;
}

.weekday-chip--active {
  border-color: var(--red);
  color: var(--red);
  font-weight: 600;
}

.habit-form__target-label {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}

.habit-form__target {
  width: 80px;
}

.reminder-hint {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-2);
}

.reminder input {
  flex: 1;
  min-width: 0;
}

.reminder-form {
  flex-direction: row;
  flex-wrap: wrap;
}

.reminder-form input {
  flex: 1;
  min-width: 160px;
}

.backup-hint {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-3);
}

.backup-actions {
  display: flex;
  gap: var(--space-2);
}

.visually-hidden {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip: rect(0 0 0 0);
}

.backup-message {
  margin-top: var(--space-2);
  font-size: var(--font-size-sm);
}
</style>
