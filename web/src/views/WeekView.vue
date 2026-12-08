<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import type { ScheduleBlock, ScheduleCategory, WeeklyGoal } from '@shared/types'
import { useScheduleStore } from '@/stores/schedule'
import { useProfileStore } from '@/stores/profile'
import { useWeeklyGoalsStore } from '@/stores/weeklyGoals'
import { addDays, dateKey, parseDateKey, weekStart } from '@/rules/dates'
import { weeklyGoalDone } from '@/rules/weeklyGoalProgress'
import PencilIcon from '@/components/PencilIcon.vue'
import FeatureTour from '@/components/FeatureTour.vue'
import { WEEK_TOUR_STEPS } from '@/config/tour'

const schedule = useScheduleStore()
const profile = useProfileStore()
const goalsStore = useWeeklyGoalsStore()

// --- guided tour ("?" button) ---
const tourOpen = ref(false)

onMounted(async () => {
  await schedule.load()
  await profile.refresh()
  await goalsStore.load()
  await schedule.materializeRepeats(monday.value, addDays(monday.value, 6))
})

const today = dateKey(new Date())
const weekOffset = ref(0)

const monday = computed(() => {
  const shifted = dateKey(addDaysToDate(parseDateKey(today), weekOffset.value * 7))
  return weekStart(shifted)
})

function addDaysToDate(date: Date, n: number): Date {
  const next = new Date(date)
  next.setDate(next.getDate() + n)
  return next
}

const days = computed(() =>
  Array.from({ length: 7 }, (_, i) => {
    const date = addDays(monday.value, i)
    const parsed = parseDateKey(date)
    return {
      date,
      weekday: ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'][i],
      dayNumber: parsed.getDate(),
      isToday: date === today,
    }
  }),
)

const weekLabel = computed(() => {
  const first = parseDateKey(monday.value)
  const last = parseDateKey(addDays(monday.value, 6))
  const fmt = (d: Date) => d.toLocaleDateString('de-DE', { day: 'numeric', month: 'short' })
  return `${fmt(first)} – ${fmt(last)}`
})

const categoryLabel: Record<ScheduleCategory, string> = {
  uni: 'Uni',
  job: 'Job',
  study: 'Lernen',
  recovery: 'Erholung',
  couple: 'Zeit zu zweit',
}

// --- time grid ---

const HOUR_H = 46

const startHour = computed(() => {
  const earliest = Math.min(
    ...schedule.blocks
      .filter((block) => block.date >= monday.value && block.date <= addDays(monday.value, 6))
      .map((block) => Number(block.start.slice(0, 2))),
    8,
  )
  return Math.max(0, earliest - 1)
})

const endHour = computed(() => {
  const latest = Math.max(
    ...schedule.blocks
      .filter((block) => block.date >= monday.value && block.date <= addDays(monday.value, 6))
      .map((block) => Number(block.end.slice(0, 2))),
    19,
  )
  return Math.min(24, latest + 1)
})

const gridHeight = computed(() => (endHour.value - startHour.value) * HOUR_H)

const hours = computed(() =>
  Array.from({ length: endHour.value - startHour.value }, (_, i) => startHour.value + i),
)

function toMin(time: string): number {
  return Number(time.slice(0, 2)) * 60 + Number(time.slice(3, 5))
}

function topFor(time: string): number {
  return ((toMin(time) - startHour.value * 60) / 60) * HOUR_H
}

function heightFor(block: ScheduleBlock): number {
  const duration = Math.max(30, toMin(block.end) - toMin(block.start))
  return (duration / 60) * HOUR_H - 2
}

/** Greedy column layout so overlapping blocks sit side by side. */
interface Positioned {
  block: ScheduleBlock
  col: number
  cols: number
}

function layoutDay(blocks: ScheduleBlock[]): Positioned[] {
  const sorted = [...blocks].sort((a, b) => a.start.localeCompare(b.start) || a.end.localeCompare(b.end))
  const result: Positioned[] = []
  let cluster: { block: ScheduleBlock; col: number }[] = []
  let columns: string[] = []

  const flush = (): void => {
    const cols = columns.length
    for (const item of cluster) result.push({ block: item.block, col: item.col, cols })
    cluster = []
    columns = []
  }

  for (const block of sorted) {
    if (cluster.length > 0 && block.start >= columns.reduce((max, end) => (end > max ? end : max), '')) {
      flush()
    }
    let col = columns.findIndex((end) => end <= block.start)
    if (col === -1) {
      col = columns.length
      columns.push(block.end)
    } else {
      columns[col] = block.end
    }
    cluster.push({ block, col })
  }
  flush()
  return result
}

function positionedFor(date: string): Positioned[] {
  return layoutDay(schedule.blocksForDate(date))
}

const nowTop = computed(() => {
  const now = new Date()
  const minutes = now.getHours() * 60 + now.getMinutes()
  if (minutes < startHour.value * 60 || minutes > endHour.value * 60) return null
  return (minutes / 60 - startHour.value) * HOUR_H
})

// --- mobile day pager ---

const mobileDay = ref(days.value.findIndex((day) => day.isToday) >= 0 ? days.value.findIndex((day) => day.isToday) : 0)

function shiftWeek(delta: number): void {
  weekOffset.value += delta
  mobileDay.value = 0
}

function nextDay(): void {
  if (mobileDay.value >= 6) {
    weekOffset.value += 1
    mobileDay.value = 0
    return
  }
  mobileDay.value += 1
}

function prevDay(): void {
  if (mobileDay.value <= 0) {
    weekOffset.value -= 1
    mobileDay.value = 6
    return
  }
  mobileDay.value -= 1
}

// --- weekly goals ---

const goals = computed(() => {
  const first = monday.value
  const last = addDays(monday.value, 6)
  return goalsStore.goals.map((goal) => ({
    ...goal,
    done: weeklyGoalDone(goal, { events: profile.events, blocks: schedule.blocks, checks: goalsStore.checks, first, last }),
  }))
})

/** Goals a calendar block can be linked to: manual counting only. */
const linkableGoals = computed(() =>
  goalsStore.goals.filter((goal) => goal.counter !== 'focusRounds' && goal.checkable !== true),
)

// --- goal editing ---

const editingGoalId = ref<string | null>(null)
const editTitle = ref('')
const editTarget = ref(1)
const editCheckable = ref(false)

const showGoalForm = ref(false)
const newTitle = ref('')
const newTarget = ref(1)
const newCheckable = ref(false)

function startGoalEdit(goal: WeeklyGoal & { done: number }): void {
  editingGoalId.value = goal.id
  editTitle.value = goal.title
  editTarget.value = goal.target
  editCheckable.value = goal.checkable === true
}

function cancelGoalEdit(): void {
  editingGoalId.value = null
}

async function saveGoalEdit(): Promise<void> {
  const goal = goalsStore.goals.find((g) => g.id === editingGoalId.value)
  const title = editTitle.value.trim()
  if (goal === undefined || title === '' || editTarget.value < 1) return
  await goalsStore.update(goal, { title, counter: goal.counter, target: editTarget.value, checkable: editCheckable.value })
  editingGoalId.value = null
}

async function removeGoal(): Promise<void> {
  const goal = goalsStore.goals.find((g) => g.id === editingGoalId.value)
  if (goal === undefined) return
  await goalsStore.remove(goal)
  editingGoalId.value = null
}

function startGoalForm(): void {
  showGoalForm.value = true
  newTitle.value = ''
  newTarget.value = 1
  newCheckable.value = false
}

async function addGoal(): Promise<void> {
  const title = newTitle.value.trim()
  if (title === '' || newTarget.value < 1) return
  // New goals count linked calendar blocks; checkable ones are ticked by hand.
  await goalsStore.add({ title, counter: 'linkedBlocks', target: newTarget.value, checkable: newCheckable.value })
  showGoalForm.value = false
}

/** Clicking tick n sets the count to n; clicking the last one unticks it. */
function toggleCheck(goal: WeeklyGoal & { done: number }, index: number): void {
  const next = goal.done === index + 1 ? index : index + 1
  void goalsStore.setChecks(goal.id, monday.value, next)
}

// --- block form ---

const showForm = ref(false)
const editingBlockId = ref<string | null>(null)
const formDate = ref(today)
const formStart = ref('08:00')
const formEnd = ref('09:00')
const formCategory = ref<ScheduleCategory>('study')
const formTitle = ref('')
const formTentative = ref(false)
const formRepeat = ref<ScheduleBlock['repeat']>('none')
const formColor = ref('')
const formGoalId = ref('')

function resetBlockForm(): void {
  editingBlockId.value = null
  formDate.value = today
  formStart.value = '08:00'
  formEnd.value = '09:00'
  formCategory.value = 'study'
  formTitle.value = ''
  formTentative.value = false
  formRepeat.value = 'none'
  formColor.value = ''
  formGoalId.value = ''
}

function cancelBlockForm(): void {
  showForm.value = false
  resetBlockForm()
}

function editBlock(block: ScheduleBlock): void {
  if (block.tentative) return
  editingBlockId.value = block.id
  formDate.value = block.date
  formStart.value = block.start
  formEnd.value = block.end
  formCategory.value = block.category
  formTitle.value = block.title ?? ''
  formTentative.value = false
  formRepeat.value = block.repeat
  formColor.value = block.color ?? ''
  formGoalId.value = block.goalId ?? ''
  showForm.value = true
}

async function saveBlock(): Promise<void> {
  if (formStart.value === '' || formEnd.value === '') return
  const input = {
    date: formDate.value,
    start: formStart.value,
    end: formEnd.value,
    category: formCategory.value,
    title: formTitle.value.trim() === '' ? null : formTitle.value.trim(),
    repeat: formRepeat.value,
    color: formColor.value === '' ? null : formColor.value,
    goalId: formGoalId.value === '' ? null : formGoalId.value,
  }
  if (editingBlockId.value !== null) {
    const block = schedule.blocks.find((item) => item.id === editingBlockId.value)
    if (block === undefined || block.tentative) return
    await schedule.updateBlock(block.id, input)
  } else {
    await schedule.addBlock({ ...input, tentative: formTentative.value })
  }
  cancelBlockForm()
}

async function confirmBlock(blockId: string): Promise<void> {
  await schedule.updateBlock(blockId, { tentative: false })
}

async function toggleBlockDone(block: ScheduleBlock): Promise<void> {
  await schedule.toggleDone(block)
  await profile.refresh()
}

// Materialize recurring occurrences for the visible week (and catch up on
// weeks the app was not opened).
watch(monday, (start) => void schedule.materializeRepeats(start, addDays(start, 6)), { immediate: true })

/** Inline style for a block with a custom color. */
function eventColor(block: ScheduleBlock): Record<string, string> {
  if (block.color === null) return {}
  return {
    borderLeftColor: block.color,
    background: `color-mix(in srgb, ${block.color} 10%, #fbfaf7)`,
  }
}
</script>

<template>
  <FeatureTour v-if="tourOpen" :steps="WEEK_TOUR_STEPS" @close="tourOpen = false" />
  <div class="week-head">
    <h1>Woche <span class="week-head__range">{{ weekLabel }}</span></h1>
    <div class="week-head__nav">
      <button
        class="page-help"
        aria-label="Hilfe: Rundgang starten"
        title="Rundgang starten"
        @click="tourOpen = true"
      >
        ?
      </button>
      <button class="button button--ghost" aria-label="Vorherige Woche" @click="shiftWeek(-1)">‹</button>
      <button class="button button--ghost" :disabled="weekOffset === 0" @click="weekOffset = 0">Heute</button>
      <button class="button button--ghost" aria-label="Nächste Woche" @click="shiftWeek(1)">›</button>
      <button
        class="button"
        :aria-label="showForm ? 'Formular schließen' : 'Termin anlegen'"
        @click="showForm ? cancelBlockForm() : (showForm = true)"
      >
        {{ showForm ? '×' : '+' }}
      </button>
    </div>
  </div>

  <div class="goals" aria-label="Wochenziele">
    <template v-for="goal in goals" :key="goal.id">
      <div v-if="editingGoalId === goal.id" class="goal goal--form">
        <input v-model="editTitle" maxlength="40" aria-label="Ziel-Name" />
        <input
          v-model.number="editTarget"
          type="number"
          min="1"
          max="50"
          class="goal-form__target num"
          aria-label="Ziel pro Woche"
        />
        <label class="goal-form__checkable">
          <input v-model="editCheckable" type="checkbox" />
          <span>Abhakbar</span>
        </label>
        <button class="button button--primary" @click="saveGoalEdit">Speichern</button>
        <button class="button button--ghost" aria-label="Ziel löschen" @click="removeGoal">Löschen</button>
        <button class="button button--ghost" aria-label="Bearbeiten abbrechen" @click="cancelGoalEdit">×</button>
      </div>
      <div v-else class="goal">
        <span class="goal__label">{{ goal.title }}</span>
        <div v-if="goal.checkable" class="goal__ticks" role="group" :aria-label="`Abhaken: ${goal.title}`">
          <button
            v-for="i in goal.target"
            :key="i"
            type="button"
            class="goal__tick"
            :class="{ 'goal__tick--done': i <= goal.done }"
            :aria-label="`${i}/${goal.target} abhaken: ${goal.title}`"
            @click="toggleCheck(goal, i - 1)"
          >
            ✓
          </button>
        </div>
        <div v-else class="goal__bar">
          <div class="goal__fill" :style="{ width: `${Math.min(100, (goal.done / goal.target) * 100)}%` }" />
        </div>
        <span class="goal__count num">{{ goal.done }}/{{ goal.target }}</span>
        <button
          class="event__action goal__edit"
          :aria-label="`Ziel bearbeiten: ${goal.title}`"
          title="Ziel bearbeiten"
          @click="startGoalEdit(goal)"
        >
          <PencilIcon />
        </button>
      </div>
    </template>
    <div v-if="showGoalForm" class="goal goal--form">
      <input v-model="newTitle" maxlength="40" placeholder="Neues Ziel" aria-label="Neues Ziel" />
      <input
        v-model.number="newTarget"
        type="number"
        min="1"
        max="50"
        class="goal-form__target num"
        aria-label="Ziel pro Woche"
      />
      <label class="goal-form__checkable">
        <input v-model="newCheckable" type="checkbox" />
        <span>Abhakbar</span>
      </label>
      <button class="button button--primary" @click="addGoal">Anlegen</button>
      <button class="button button--ghost" aria-label="Abbrechen" @click="showGoalForm = false">×</button>
    </div>
    <button v-else class="button button--ghost goals__add" @click="startGoalForm">+ Ziel</button>
  </div>

  <form v-if="showForm" class="block-form" @submit.prevent="saveBlock">
    <div class="block-form__row">
      <input v-model="formDate" type="date" aria-label="Datum" />
      <input v-model="formStart" type="time" aria-label="Start" />
      <input v-model="formEnd" type="time" aria-label="Ende" />
    </div>
    <div class="block-form__row">
      <select v-model="formCategory" aria-label="Kategorie">
        <option v-for="cat in schedule.categories" :key="cat.id" :value="cat.id">{{ cat.label }}</option>
      </select>
      <input v-model="formTitle" type="text" placeholder="Titel (optional)" aria-label="Titel" />
    </div>
    <div class="block-form__row">
      <select v-model="formRepeat" aria-label="Wiederholung">
        <option value="none">Nicht wiederholen</option>
        <option value="weekly">Wöchentlich</option>
        <option value="biweekly">Alle 2 Wochen</option>
      </select>
      <select v-model="formGoalId" aria-label="Wochenziel">
        <option value="">Kein Wochenziel</option>
        <option v-for="goal in linkableGoals" :key="goal.id" :value="goal.id">{{ goal.title }}</option>
      </select>
    </div>
    <div class="block-form__row">
      <div class="block-form__color">
        <input
          type="color"
          :value="formColor === '' ? '#8a877f' : formColor"
          aria-label="Eigene Farbe wählen"
          @input="formColor = ($event.target as HTMLInputElement).value"
        />
        <button
          v-if="formColor !== ''"
          type="button"
          class="button button--ghost block-form__color-reset"
          @click="formColor = ''"
        >
          Auto-Farbe
        </button>
      </div>
    </div>
    <label v-if="editingBlockId === null" class="block-form__tentative">
      <input v-model="formTentative" type="checkbox" />
      <span>Nur Vorschlag (noch nicht bestätigt)</span>
    </label>
    <div class="block-form__actions">
      <button type="submit" class="button button--primary">
        {{ editingBlockId === null ? 'Hinzufügen' : 'Speichern' }}
      </button>
      <button type="button" class="button button--ghost" @click="cancelBlockForm">Abbrechen</button>
    </div>
  </form>

  <!-- Desktop: full week -->
  <div class="cal cal--week" role="table" aria-label="Wochenkalender">
    <div class="cal__head">
      <div class="cal__gutter" />
      <div v-for="day in days" :key="day.date" class="cal__day-head" :class="{ 'cal__day-head--today': day.isToday }">
        {{ day.weekday }} <span class="num cal__day-num">{{ day.dayNumber }}</span>
      </div>
    </div>
    <div class="cal__body" :style="{ height: `${gridHeight}px` }">
      <div class="cal__gutter cal__gutter--hours">
        <span v-for="hour in hours" :key="hour" class="cal__hour num" :style="{ top: `${(hour - startHour) * HOUR_H}px` }">
          {{ String(hour).padStart(2, '0') }}
        </span>
      </div>
      <div v-for="day in days" :key="day.date" class="cal__day" :class="{ 'cal__day--today': day.isToday }">
        <div
          v-for="pos in positionedFor(day.date)"
          :key="pos.block.id"
          class="event"
          :class="{ 'event--done': pos.block.done, 'event--tentative': pos.block.tentative }"
          :data-cat="pos.block.category"
          :style="{ top: `${topFor(pos.block.start)}px`, height: `${heightFor(pos.block)}px`, left: `calc(${(pos.col / pos.cols) * 100}% + 2px)`, width: `calc(${100 / pos.cols}% - 4px)`, ...eventColor(pos.block) }"
        >
          <div class="event__main">
            <span class="event__title">{{ pos.block.title ?? categoryLabel[pos.block.category] }}</span>
            <span class="event__time num">{{ pos.block.start }}–{{ pos.block.end }}</span>
          </div>
          <div class="event__actions">
            <label
              v-if="pos.block.category === 'recovery' || pos.block.category === 'couple' || pos.block.goalId != null"
              class="event__check"
            >
              <input
                type="checkbox"
                :checked="pos.block.done"
                :aria-label="`Erledigt: ${pos.block.start} ${pos.block.category}`"
                @change="toggleBlockDone(pos.block)"
              />
            </label>
            <button
              v-if="pos.block.tentative"
              class="event__action"
              :aria-label="`Bestätigen: ${pos.block.start}`"
              title="Bestätigen"
              @click="confirmBlock(pos.block.id)"
            >
              ✓
            </button>
            <button
              v-if="!pos.block.tentative"
              class="event__action"
              :aria-label="`Bearbeiten: ${pos.block.start} ${pos.block.category}`"
              title="Bearbeiten"
              @click="editBlock(pos.block)"
            >
              <PencilIcon />
            </button>
            <button
              class="event__action"
              :aria-label="`Löschen: ${pos.block.start} ${pos.block.category}`"
              title="Löschen"
              @click="schedule.deleteBlock(pos.block.id)"
            >
              ×
            </button>
          </div>
        </div>
        <div v-if="day.isToday && nowTop !== null" class="cal__now" :style="{ top: `${nowTop}px` }" />
      </div>
    </div>
  </div>

  <!-- Mobile: single day -->
  <div class="cal cal--day">
    <div class="cal__pager">
      <button class="button button--ghost" aria-label="Vorheriger Tag" @click="prevDay">‹</button>
      <span class="cal__pager-label">
        {{ days[mobileDay]?.weekday }} <span class="num">{{ days[mobileDay]?.dayNumber }}.</span>
        <span v-if="days[mobileDay]?.isToday" class="cal__today-tag">heute</span>
      </span>
      <button class="button button--ghost" aria-label="Nächster Tag" @click="nextDay">›</button>
    </div>
    <div class="cal__body" :style="{ height: `${gridHeight}px` }">
      <div class="cal__gutter cal__gutter--hours">
        <span v-for="hour in hours" :key="hour" class="cal__hour num" :style="{ top: `${(hour - startHour) * HOUR_H}px` }">
          {{ String(hour).padStart(2, '0') }}
        </span>
      </div>
      <div class="cal__day">
        <div
          v-for="pos in positionedFor(days[mobileDay]?.date ?? monday)"
          :key="pos.block.id"
          class="event"
          :class="{ 'event--done': pos.block.done, 'event--tentative': pos.block.tentative }"
          :data-cat="pos.block.category"
          :style="{ top: `${topFor(pos.block.start)}px`, height: `${heightFor(pos.block)}px`, ...eventColor(pos.block) }"
        >
          <div class="event__main">
            <span class="event__title">{{ pos.block.title ?? categoryLabel[pos.block.category] }}</span>
            <span class="event__time num">{{ pos.block.start }}–{{ pos.block.end }}</span>
          </div>
          <div class="event__actions">
            <label
              v-if="pos.block.category === 'recovery' || pos.block.category === 'couple' || pos.block.goalId != null"
              class="event__check"
            >
              <input
                type="checkbox"
                :checked="pos.block.done"
                :aria-label="`Erledigt: ${pos.block.start} ${pos.block.category}`"
                @change="toggleBlockDone(pos.block)"
              />
            </label>
            <button
              v-if="pos.block.tentative"
              class="event__action"
              :aria-label="`Bestätigen: ${pos.block.start}`"
              title="Bestätigen"
              @click="confirmBlock(pos.block.id)"
            >
              ✓
            </button>
            <button
              v-if="!pos.block.tentative"
              class="event__action"
              :aria-label="`Bearbeiten: ${pos.block.start} ${pos.block.category}`"
              title="Bearbeiten"
              @click="editBlock(pos.block)"
            >
              <PencilIcon />
            </button>
            <button
              class="event__action"
              :aria-label="`Löschen: ${pos.block.start} ${pos.block.category}`"
              title="Löschen"
              @click="schedule.deleteBlock(pos.block.id)"
            >
              ×
            </button>
          </div>
        </div>
        <div v-if="days[mobileDay]?.isToday && nowTop !== null" class="cal__now" :style="{ top: `${nowTop}px` }" />
      </div>
    </div>
  </div>

  <p class="cal__legend" aria-hidden="true">
    <span class="chip" data-cat="uni">Uni</span>
    <span class="chip" data-cat="job">Job</span>
    <span class="chip" data-cat="study">Lernen</span>
    <span class="chip" data-cat="recovery">Erholung</span>
    <span class="chip" data-cat="couple">Zeit zu zweit</span>
  </p>
</template>

<style scoped>
.week-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--space-3);
  flex-wrap: wrap;
  margin-bottom: var(--space-4);
}

.week-head__range {
  font-family: var(--font-body);
  font-size: var(--font-size-base);
  font-weight: 400;
  color: var(--ink-2);
  margin-left: var(--space-2);
}

.week-head__nav {
  display: flex;
  gap: var(--space-2);
  align-items: center;
}

/* goals strip */
.goals {
  display: flex;
  gap: var(--space-5);
  flex-wrap: wrap;
  padding: var(--space-3) 0;
  border-top: 1px dotted var(--line);
  border-bottom: 1px dotted var(--line);
  margin-bottom: var(--space-4);
}

.goal {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  min-width: 160px;
}

.goal__label {
  font-size: var(--font-size-sm);
  color: var(--ink-2);
  width: 74px;
  flex-shrink: 0;
}

.goal__bar {
  flex: 1;
  height: 6px;
  background: var(--bg-raised);
  border: 1px solid var(--line);
  border-radius: 999px;
  overflow: hidden;
}

.goal__ticks {
  flex: 1;
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
}

.goal__tick {
  min-height: 22px;
  min-width: 22px;
  padding: 0;
  font-size: 12px;
  line-height: 1;
  color: var(--ink-3);
  background: var(--bg-raised);
  border: 1px solid var(--line);
  border-radius: var(--radius);
  cursor: pointer;
}

.goal__tick--done {
  color: var(--bg-raised);
  background: var(--yellow);
  border-color: var(--yellow);
}

.goal-form__checkable {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}

.goal__fill {
  height: 100%;
  background: var(--yellow);
}

.goal__count {
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}

.goal__edit {
  min-height: 28px;
  min-width: 28px;
}

.goal--form {
  flex-basis: 100%;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.goal--form input,
.goal--form select {
  min-height: 44px;
}

.goal-form__target {
  width: 72px;
}

.goals__add {
  min-height: 44px;
}

/* block form */
.block-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
  padding: var(--space-3);
  border: 1px dotted var(--line);
  border-radius: var(--radius);
}

.block-form__row {
  display: flex;
  gap: var(--space-2);
}

.block-form__row > * {
  flex: 1;
  min-width: 0;
}

.block-form__tentative {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}

.block-form__tentative input {
  min-height: 0;
  width: 18px;
  height: 18px;
}

.block-form__actions {
  display: flex;
  gap: var(--space-2);
}

.block-form__actions .button {
  flex: 1;
}

.block-form__color {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  flex: 1;
  min-width: 0;
}

.block-form__color input[type='color'] {
  width: 56px;
  padding: 3px;
  min-height: 44px;
  cursor: pointer;
}

.block-form__color-reset {
  min-height: 40px;
  font-size: var(--font-size-sm);
}

/* calendar */
.cal {
  border-top: 1px solid var(--line);
}

.cal__head {
  display: grid;
  grid-template-columns: 48px repeat(7, 1fr);
  border-bottom: 1px solid var(--line);
}

.cal__day-head {
  padding: var(--space-2) var(--space-1);
  font-size: var(--font-size-sm);
  color: var(--ink-2);
  text-align: left;
  overflow: hidden;
  white-space: nowrap;
}

.cal__day-head--today,
.cal__day--today .cal__day-head {
  color: var(--ink);
  font-weight: 600;
}

.cal__day-num {
  font-size: var(--font-size-base);
}

.cal__gutter--hours {
  position: relative;
}

.cal__hour {
  position: absolute;
  right: 8px;
  transform: translateY(-6px);
  font-size: 11px;
  color: var(--ink-3);
}

.cal__body {
  display: grid;
  grid-template-columns: 48px repeat(7, 1fr);
  position: relative;
}

.cal__day {
  position: relative;
  border-left: 1px solid var(--line);
  background-image: repeating-linear-gradient(
    to bottom,
    transparent 0,
    transparent calc(var(--hour-h, 46px) - 1px),
    var(--line) calc(var(--hour-h, 46px) - 1px),
    var(--line) var(--hour-h, 46px)
  );
  background-attachment: local;
  min-width: 0;
}

.cal__day--today {
  background-color: rgba(215, 25, 33, 0.03);
}

.cal__now {
  position: absolute;
  left: 0;
  right: 0;
  height: 0;
  border-top: 1.5px solid var(--red);
  z-index: 3;
}

.cal__now::before {
  content: '';
  position: absolute;
  left: -3px;
  top: -3.5px;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--red);
}

/* events */
.event {
  position: absolute;
  z-index: 2;
  background: var(--bg-raised);
  border: 1px solid var(--line);
  border-left: 3px solid var(--ink-3);
  border-radius: var(--radius);
  padding: 3px 6px;
  font-size: 11.5px;
  line-height: 1.3;
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 4px;
  overflow: hidden;
  min-width: 0;
}

.event[data-cat='uni'] {
  border-left-color: var(--ink);
}

.event[data-cat='study'] {
  border-left-color: var(--ink-2);
}

.event[data-cat='recovery'] {
  border-left-color: var(--yellow);
}

.event[data-cat='couple'] {
  border-left-color: var(--red);
}

.event--tentative {
  border-style: dotted;
  border-left-style: solid;
  background: transparent;
}

.event--done .event__title {
  color: var(--ink-3);
  text-decoration: line-through;
}

.event__main {
  display: flex;
  flex-direction: column;
  min-width: 0;
  flex: 1;
}

.event__title {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-weight: 600;
}

.event__time {
  color: var(--ink-3);
  font-size: 10.5px;
}

.event__actions {
  display: flex;
  align-items: center;
  gap: 2px;
  flex-shrink: 0;
}

.event__check input {
  width: 16px;
  height: 16px;
  display: block;
}

.event__action {
  display: grid;
  place-items: center;
  background: transparent;
  border: none;
  color: var(--ink-3);
  line-height: 1;
  padding: 2px;
  min-height: 24px;
  min-width: 24px;
  cursor: pointer;
}

.event__action :deep(svg) {
  width: 14px;
  height: 14px;
}

.event__action:hover {
  color: var(--ink);
}

.cal__legend {
  display: flex;
  gap: var(--space-4);
  flex-wrap: wrap;
  padding-top: var(--space-3);
  font-size: 12px;
}

/* mobile: single day pager; desktop: week grid */
.cal--day {
  display: block;
}

.cal--day .cal__body {
  grid-template-columns: 48px 1fr;
}

/* absolutely positioned events shrink to content unless given full width */
.cal--day .event {
  left: 2px;
  right: 2px;
  width: auto;
}

.cal--week {
  display: none;
}

.cal__pager {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: var(--space-2) 0;
}

.cal__pager-label {
  font-family: var(--font-display);
  font-weight: 600;
}

.cal__today-tag {
  font-family: var(--font-body);
  font-size: 11px;
  color: var(--red);
  margin-left: var(--space-2);
}

@media (min-width: 768px) {
  .cal--week {
    display: block;
  }

  .cal--day {
    display: none;
  }

  .event {
    font-size: 12px;
  }
}

/* Landscape phones: the 7 week columns are very narrow, so stack the
   event content vertically and shrink the action buttons. */
@media (min-width: 768px) and (orientation: landscape) and (max-height: 500px) and (pointer: coarse) {
  .week-head {
    align-items: center;
  }

  .week-head__nav .button {
    min-height: 32px;
    padding: 2px 8px;
  }

  .event {
    flex-direction: column;
    align-items: stretch;
    gap: 2px;
    padding: 2px 4px;
  }

  .event__title {
    white-space: normal;
  }

  .event__actions {
    justify-content: flex-end;
  }

  .event__action {
    min-height: 16px;
    min-width: 16px;
    padding: 1px;
  }

  .event__action :deep(svg) {
    width: 10px;
    height: 10px;
  }

  .event__check input {
    width: 12px;
    height: 12px;
  }
}
</style>
