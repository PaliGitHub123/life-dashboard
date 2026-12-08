<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import type { FunTask, Milestone, MilestoneKind } from '@shared/types'
import { useCompassStore, whyQuestion, type CompassField, type CompassQuestionField } from '@/stores/compass'
import { useHabitsStore } from '@/stores/habits'
import { db } from '@/db/database'
import { compassStats, type CompassStats } from '@/rules/compassStats'
import { dateKey } from '@/rules/dates'
import PencilIcon from '@/components/PencilIcon.vue'
import FeatureTour from '@/components/FeatureTour.vue'
import { COMPASS_TOUR_STEPS } from '@/config/tour'

const compass = useCompassStore()
const habits = useHabitsStore()

// --- guided tour ("?" button) ---
const tourOpen = ref(false)

onMounted(() => {
  void init()
})

// --- Mein Warum ---
// Local drafts so typing survives re-renders while the entry loads;
// each field is saved on its own for the later field-level sync.
const drafts = reactive<Record<CompassField, string>>({
  whyStudy: '',
  wantToReach: '',
  whatExcited: '',
})

async function init(): Promise<void> {
  await compass.load()
  drafts.whyStudy = compass.entry?.whyStudy ?? ''
  drafts.wantToReach = compass.entry?.wantToReach ?? ''
  drafts.whatExcited = compass.entry?.whatExcited ?? ''
  await habits.load()
  await loadStats()
}

async function saveWhy(field: CompassField, event: Event): Promise<void> {
  const target = event.target
  if (!(target instanceof HTMLTextAreaElement)) return
  await compass.saveEntryField(field, target.value)
}

// --- Editable questions ---
// Each question can be reworded; an empty question falls back to the default
// (see whyQuestion in the store). Questions are saved as their own fields so
// the later sync merges them separately.

const WHY_FIELDS: CompassField[] = ['whyStudy', 'wantToReach', 'whatExcited']

const editingQuestion = ref<CompassQuestionField | null>(null)
const questionDraft = ref('')

function startQuestionEdit(field: CompassField): void {
  editingQuestion.value = `${field}Question` as CompassQuestionField
  const saved = compass.entry?.[`${field}Question` as CompassQuestionField]?.trim() ?? ''
  questionDraft.value = saved
}

function cancelQuestionEdit(): void {
  editingQuestion.value = null
}

async function saveQuestionEdit(): Promise<void> {
  const field = editingQuestion.value
  if (field === null) return
  await compass.saveEntryField(field, questionDraft.value.trim())
  editingQuestion.value = null
}

// --- Das habe ich schon geschafft ---

const stats = ref<CompassStats | null>(null)

async function loadStats(): Promise<void> {
  const [events, focusSessions] = await Promise.all([db.events.toArray(), db.focusSessions.toArray()])
  stats.value = compassStats(events, focusSessions, habits.habits, dateKey(new Date()))
}

const statsEmpty = computed(
  () =>
    stats.value !== null &&
    stats.value.focusMinutes === 0 &&
    stats.value.questsCompleted === 0 &&
    stats.value.longestStreak === 0,
)

const focusHours = computed(() =>
  stats.value === null ? '' : (Math.round(stats.value.focusMinutes / 6) / 10).toLocaleString('de-DE'),
)

// --- Zwischenziele ---

const kindLabel: Record<MilestoneKind, string> = {
  semester: 'Semester',
  exam: 'Prüfung',
  job: 'Job',
  goal: 'Ziel',
}

const milestoneTitle = ref('')
const milestoneDate = ref('')
const milestoneKind = ref<MilestoneKind>('semester')

async function addMilestone(): Promise<void> {
  const title = milestoneTitle.value.trim()
  if (title === '' || milestoneDate.value === '') return
  await compass.addMilestone({ title, date: milestoneDate.value, kind: milestoneKind.value })
  milestoneTitle.value = ''
  milestoneDate.value = ''
  milestoneKind.value = 'semester'
}

const editingMilestoneId = ref<string | null>(null)
const editTitle = ref('')
const editDate = ref('')
const editKind = ref<MilestoneKind>('semester')

function startMilestoneEdit(milestone: Milestone): void {
  editingMilestoneId.value = milestone.id
  editTitle.value = milestone.title
  editDate.value = milestone.date
  editKind.value = milestone.kind
}

function cancelMilestoneEdit(): void {
  editingMilestoneId.value = null
}

async function saveMilestoneEdit(): Promise<void> {
  const milestone = compass.milestones.find((m) => m.id === editingMilestoneId.value)
  const title = editTitle.value.trim()
  if (milestone === undefined || title === '' || editDate.value === '') return
  await compass.updateMilestone(milestone, { title, date: editDate.value, kind: editKind.value })
  editingMilestoneId.value = null
}

async function toggleDone(milestone: Milestone, event: Event): Promise<void> {
  const target = event.target
  if (!(target instanceof HTMLInputElement)) return
  await compass.setMilestoneDone(milestone, target.checked)
}

async function removeMilestone(milestone: Milestone): Promise<void> {
  await compass.deleteMilestone(milestone)
}

function formatDate(date: string): string {
  return new Date(`${date}T00:00:00`).toLocaleDateString('de-DE', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  })
}

function daysLabel(date: string): string {
  const target = new Date(`${date}T00:00:00`).getTime()
  const today = new Date(`${dateKey(new Date())}T00:00:00`).getTime()
  const days = Math.round((target - today) / 86_400_000)
  if (days === 1) return 'morgen'
  if (days === 0) return 'heute'
  if (days > 1) return `in ${days} Tagen`
  if (days === -1) return 'gestern'
  return `vor ${-days} Tagen`
}

// --- Kleiner Neustart ---

const restartMessage = ref('')

async function startRestart(): Promise<void> {
  const task = await compass.restart()
  restartMessage.value =
    task === null
      ? 'Noch keine Spaßaufgabe vorhanden. Leg zuerst eine an.'
      : `Los geht's: ${task.title} — 15 Minuten, ohne Pflicht.`
}

const funTaskTitle = ref('')
const funTaskError = ref('')

async function addFunTask(): Promise<void> {
  const title = funTaskTitle.value.trim()
  if (title === '') return
  try {
    await compass.addFunTask(title)
    funTaskTitle.value = ''
    funTaskError.value = ''
  } catch {
    funTaskError.value = 'Titel: 1 bis 80 Zeichen.'
  }
}

async function removeFunTask(task: FunTask): Promise<void> {
  await compass.deleteFunTask(task)
}
</script>

<template>
  <FeatureTour v-if="tourOpen" :steps="COMPASS_TOUR_STEPS" @close="tourOpen = false" />
  <div class="page-head">
    <h1>Kompass</h1>
    <button
      class="page-help"
      aria-label="Hilfe: Rundgang starten"
      title="Rundgang starten"
      @click="tourOpen = true"
    >
      ?
    </button>
  </div>

  <section class="section" aria-label="Mein Warum">
    <h2>Mein Warum</h2>
    <div v-for="(field, index) in WHY_FIELDS" :key="field" class="why-field">
      <template v-if="editingQuestion === `${field}Question`">
        <form class="why-question-edit" @submit.prevent="saveQuestionEdit">
          <input
            v-model="questionDraft"
            type="text"
            maxlength="120"
            :aria-label="`Frage ${index + 1} anpassen`"
          />
          <button type="submit" class="button button--primary" aria-label="Frage speichern">
            Speichern
          </button>
          <button
            type="button"
            class="icon-button"
            aria-label="Frage bearbeiten abbrechen"
            title="Frage bearbeiten abbrechen"
            @click="cancelQuestionEdit"
          >
            ×
          </button>
        </form>
      </template>
      <template v-else>
        <div class="why-field__head">
          <label :for="`why-${field}`">{{ whyQuestion(field, compass.entry) }}</label>
          <button
            class="icon-button"
            :aria-label="`Frage ${index + 1} bearbeiten`"
            title="Frage bearbeiten"
            @click="startQuestionEdit(field)"
          >
            <PencilIcon />
          </button>
        </div>
        <textarea
          :id="`why-${field}`"
          rows="3"
          v-model="drafts[field]"
          :aria-label="whyQuestion(field, compass.entry)"
          @change="saveWhy(field, $event)"
        />
      </template>
    </div>
    <p class="faint why-hint">Änderungen werden sofort gespeichert. Über den Stift passt du die Fragen an.</p>
  </section>

  <section class="section" aria-label="Das habe ich schon geschafft">
    <h2>Das habe ich schon geschafft</h2>
    <p v-if="statsEmpty" class="muted">Es geht los, sobald du die erste Runde machst.</p>
    <dl v-else-if="stats !== null" class="stats-grid">
      <div class="stat">
        <dt class="faint">Fokusstunden</dt>
        <dd class="num">{{ focusHours }}</dd>
      </div>
      <div class="stat">
        <dt class="faint">Erledigte To-dos</dt>
        <dd class="num">{{ stats.questsCompleted }}</dd>
      </div>
      <div class="stat">
        <dt class="faint">Längste Serie</dt>
        <dd class="num">{{ stats.longestStreak }} Tage</dd>
      </div>
      <div class="stat">
        <dt class="faint">Seit dem ersten Eintrag</dt>
        <dd class="num">{{ stats.daysSinceFirstEntry }} Tage</dd>
      </div>
    </dl>
  </section>

  <section class="section" aria-label="Zwischenziele">
    <h2>Zwischenziele</h2>
    <ul v-if="compass.milestones.length > 0" class="milestone-list">
      <li
        v-for="milestone in compass.milestones"
        :key="milestone.id"
        class="milestone"
        :class="{ 'milestone--next': milestone.id === compass.nextMilestone?.id, 'milestone--done': milestone.doneAt !== null, 'milestone--edit': editingMilestoneId === milestone.id }"
      >
        <template v-if="editingMilestoneId === milestone.id">
          <form class="milestone-form" @submit.prevent="saveMilestoneEdit">
            <input
              v-model="editTitle"
              type="text"
              maxlength="80"
              aria-label="Zwischenziel Titel"
            />
            <input v-model="editDate" type="date" aria-label="Zwischenziel Datum" />
            <select v-model="editKind" aria-label="Zwischenziel Art">
              <option value="semester">Semester</option>
              <option value="exam">Prüfung</option>
              <option value="job">Job</option>
              <option value="goal">Ziel</option>
            </select>
            <button
              type="submit"
              class="button button--primary"
              :disabled="editTitle.trim() === '' || editDate === ''"
            >
              Speichern
            </button>
            <button
              type="button"
              class="icon-button"
              aria-label="Bearbeiten abbrechen"
              title="Bearbeiten abbrechen"
              @click="cancelMilestoneEdit"
            >
              ×
            </button>
          </form>
        </template>
        <template v-else>
          <input
            type="checkbox"
            :checked="milestone.doneAt !== null"
            :aria-label="`Erledigt: ${milestone.title}`"
            @change="toggleDone(milestone, $event)"
          />
          <span class="milestone__title">{{ milestone.title }}</span>
          <span class="chip">{{ kindLabel[milestone.kind] }}</span>
          <span class="num milestone__date">
            {{ formatDate(milestone.date) }}
            <template v-if="milestone.doneAt === null">· {{ daysLabel(milestone.date) }}</template>
          </span>
          <button
            class="icon-button"
            :aria-label="`Zwischenziel bearbeiten: ${milestone.title}`"
            title="Zwischenziel bearbeiten"
            @click="startMilestoneEdit(milestone)"
          >
            <PencilIcon />
          </button>
          <button
            class="icon-button"
            :aria-label="`Zwischenziel löschen: ${milestone.title}`"
            title="Zwischenziel löschen"
            @click="removeMilestone(milestone)"
          >
            ×
          </button>
        </template>
      </li>
    </ul>
    <p v-else class="muted">Noch keine Zwischenziele.</p>
    <form class="milestone-form" @submit.prevent="addMilestone">
      <input
        v-model="milestoneTitle"
        type="text"
        maxlength="80"
        aria-label="Zwischenziel Titel"
        placeholder="z. B. drittes Semester"
      />
      <input v-model="milestoneDate" type="date" aria-label="Zwischenziel Datum" />
      <select v-model="milestoneKind" aria-label="Zwischenziel Art">
        <option value="semester">Semester</option>
        <option value="exam">Prüfung</option>
        <option value="job">Job</option>
        <option value="goal">Ziel</option>
      </select>
      <button type="submit" class="button" :disabled="milestoneTitle.trim() === '' || milestoneDate === ''">
        Hinzufügen
      </button>
    </form>
  </section>

  <section class="section" aria-label="Kleiner Neustart">
    <h2>Kleiner Neustart</h2>
    <p class="faint restart-hint">
      Eine zufällige Spaßaufgabe und 15 Minuten Fokus — ohne Pflicht, mit den normalen XP.
    </p>
    <button class="button button--primary" aria-label="Kleiner Neustart starten" @click="startRestart">
      Kleiner Neustart
    </button>
    <p v-if="restartMessage !== ''" class="restart-message muted">{{ restartMessage }}</p>
    <ul v-if="compass.funTasks.length > 0" class="funtask-list">
      <li v-for="task in compass.funTasks" :key="task.id" class="funtask">
        <span class="funtask__title">{{ task.title }}</span>
        <button
          class="button button--ghost"
          :aria-label="`Spaßaufgabe löschen: ${task.title}`"
          @click="removeFunTask(task)"
        >
          ×
        </button>
      </li>
    </ul>
    <p v-else class="muted">Noch keine Spaßaufgaben.</p>
    <form class="funtask-form" @submit.prevent="addFunTask">
      <input
        v-model="funTaskTitle"
        type="text"
        maxlength="80"
        aria-label="Neue Spaßaufgabe"
        placeholder="z. B. Mit einer kleinen Idee spielen"
      />
      <button type="submit" class="button" :disabled="funTaskTitle.trim() === ''">Hinzufügen</button>
    </form>
    <p v-if="funTaskError !== ''" class="funtask-error muted">{{ funTaskError }}</p>
  </section>

  <section class="section" aria-label="Beratungshinweis">
    <p class="faint advice">
      Hält die fehlende Motivation über Wochen an, oder fühlt sich vieles leer an, kann die
      psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos.
    </p>
  </section>
</template>

<style scoped>
.why-field {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  margin-bottom: var(--space-3);
}

.why-field__head {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}

.why-field__head label {
  flex: 1;
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}

.why-question-edit {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

.why-question-edit input {
  width: 100%;
}

@media (min-width: 768px) {
  .why-question-edit {
    flex-direction: row;
  }

  .why-question-edit input {
    flex: 1;
    width: auto;
  }
}

.why-hint {
  font-size: var(--font-size-sm);
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--space-4);
  margin: 0;
}

.stat dd {
  margin: 0;
  font-size: var(--font-size-lg);
  font-weight: 600;
}

.stat dt {
  font-size: var(--font-size-sm);
}

.milestone-list,
.funtask-list {
  display: flex;
  flex-direction: column;
  margin-bottom: var(--space-3);
}

.milestone,
.funtask {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.milestone:last-child,
.funtask:last-child {
  border-bottom: none;
}

.milestone--next .milestone__title {
  font-weight: 600;
}

.milestone--next::before {
  content: '';
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: var(--red);
  flex-shrink: 0;
}

.milestone--done .milestone__title,
.milestone--done .milestone__date {
  color: var(--ink-3);
}

.milestone__title,
.funtask__title {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.milestone__date {
  white-space: nowrap;
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}

.milestone-form,
.funtask-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

/* The title input always gets the width it needs to show what you type. */
.milestone-form {
  flex-wrap: wrap;
}

.milestone-form input[type='text'] {
  width: 100%;
}

.milestone--edit {
  display: block;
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

.milestone-form select {
  width: 100%;
}

@media (min-width: 768px) {
  .milestone-form {
    flex-direction: row;
  }

  .milestone-form select {
    width: auto;
  }

  .milestone-form input[type='text'] {
    flex: 1 1 240px;
    width: auto;
  }
}

.restart-hint {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-3);
}

.restart-message {
  margin-top: var(--space-2);
  font-size: var(--font-size-sm);
}

.funtask-form {
  flex-direction: row;
  flex-wrap: wrap;
}

.funtask-form input {
  flex: 1;
  min-width: 160px;
}

.funtask-error {
  margin-top: var(--space-2);
  font-size: var(--font-size-sm);
}
</style>
