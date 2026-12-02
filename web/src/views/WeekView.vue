<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import type { ScheduleCategory } from '@shared/types'
import { useScheduleStore } from '@/stores/schedule'
import type { PlanTemplateEntry } from '@/db/seed'
import { useProfileStore } from '@/stores/profile'
import { db } from '@/db/database'
import { createEntity } from '@/db/repo'
import { weeklyPlanTemplate } from '@/db/seed'
import { dateKey, weekStart, addDays } from '@/rules/dates'

const schedule = useScheduleStore()
const profile = useProfileStore()

onMounted(() => {
  void schedule.load()
  void profile.refresh()
})

const today = dateKey(new Date())
const monday = weekStart(today)

const days = computed(() =>
  Array.from({ length: 7 }, (_, i) => {
    const date = addDays(monday, i)
    return {
      date,
      label: ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'][i],
      isToday: date === today,
    }
  }),
)

const categoryLabel: Record<ScheduleCategory, string> = {
  uni: 'Uni',
  job: 'Job',
  study: 'Lernen',
  recovery: 'Erholung',
  couple: 'Zeit zu zweit',
}

const goals = computed(() => {
  const weekEvents = profile.events.filter((event) => {
    const day = dateKey(event.at)
    return day >= monday && day <= addDays(monday, 6)
  })
  const focusRounds = weekEvents.filter(
    (event) => event.type === 'focus_session_completed' && (event.kind === 'round15' || event.kind === 'round25'),
  ).length
  const recovery = weekEvents.filter(
    (event) => event.type === 'schedule_block_completed' && event.category === 'recovery',
  ).length
  const couple = weekEvents.filter(
    (event) => event.type === 'schedule_block_completed' && event.category === 'couple',
  ).length
  const g = profile.config.weeklyGoals
  return [
    { label: 'Fokusrunden', done: focusRounds, target: g.focusRounds },
    { label: 'Erholungsblöcke', done: recovery, target: g.recoveryBlocks },
    { label: 'Termine zu zweit', done: couple, target: g.coupleBlocks },
  ]
})

// --- Block form ---
const showForm = ref(false)
const formDate = ref(today)
const formStart = ref('')
const formEnd = ref('')
const formCategory = ref<ScheduleCategory>('study')
const formTitle = ref('')
const formTentative = ref(false)

async function addBlock(): Promise<void> {
  if (formStart.value === '' || formEnd.value === '') return
  await schedule.addBlock({
    date: formDate.value,
    start: formStart.value,
    end: formEnd.value,
    category: formCategory.value,
    title: formTitle.value.trim() === '' ? null : formTitle.value.trim(),
    tentative: formTentative.value,
  })
  showForm.value = false
  formStart.value = ''
  formEnd.value = ''
  formTitle.value = ''
  formTentative.value = false
}

async function fillFromPlan(): Promise<void> {
  for (const entry of weeklyPlanTemplate as PlanTemplateEntry[]) {
    const date = addDays(monday, entry.weekday - 1)
    const exists = schedule
      .blocksForDate(date)
      .some((block) => block.start === entry.start && block.category === entry.category)
    if (!exists) {
      await createEntity(db.scheduleBlocks, {
        date,
        start: entry.start,
        end: entry.end,
        category: entry.category,
        title: entry.title,
        tentative: entry.tentative,
        done: false,
      })
    }
  }
  await schedule.refresh()
}

/** Confirms a tentative job block (suggestion -> confirmed). */
async function confirmBlock(blockId: string): Promise<void> {
  await schedule.updateBlock(blockId, { tentative: false })
}
</script>

<template>
  <h1>Woche</h1>

  <section class="card">
    <h2 class="card-title">Wochenziele</h2>
    <ul class="goal-list">
      <li v-for="goal in goals" :key="goal.label" class="goal">
        <span class="goal__label">{{ goal.label }}</span>
        <div class="goal__bar" role="progressbar" :aria-valuenow="goal.done" :aria-valuemax="goal.target">
          <div class="goal__fill" :style="{ width: `${Math.min(100, (goal.done / goal.target) * 100)}%` }" />
        </div>
        <span class="goal__count muted">{{ goal.done }}/{{ goal.target }}</span>
      </li>
    </ul>
  </section>

  <section class="card">
    <div class="week-head">
      <h2 class="card-title">Plan ({{ monday }})</h2>
      <div class="week-head__actions">
        <button class="button button--ghost" @click="fillFromPlan">Aus Plan füllen</button>
        <button class="button" @click="showForm = !showForm">Block</button>
      </div>
    </div>

    <form v-if="showForm" class="block-form" @submit.prevent="addBlock">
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
      <label class="block-form__tentative">
        <input v-model="formTentative" type="checkbox" />
        <span>Nur Vorschlag (noch nicht bestätigt)</span>
      </label>
      <button type="submit" class="button button--primary">Hinzufügen</button>
    </form>

    <div class="week-grid">
      <div v-for="day in days" :key="day.date" class="day" :class="{ 'day--today': day.isToday }">
        <div class="day__head">
          <span>{{ day.label }}</span>
          <span class="faint">{{ day.date.slice(8) }}</span>
        </div>
        <ul class="day__blocks">
          <li v-for="block in schedule.blocksForDate(day.date)" :key="block.id" class="entry">
            <label v-if="block.category === 'recovery' || block.category === 'couple'" class="entry__check">
              <input
                type="checkbox"
                :checked="block.done"
                :aria-label="`Erledigt: ${block.start} ${categoryLabel[block.category]}`"
                @change="schedule.toggleDone(block)"
              />
            </label>
            <div class="entry__main">
              <span class="entry__time">{{ block.start }}–{{ block.end }}</span>
              <span class="entry__cat" :data-cat="block.category">{{ categoryLabel[block.category] }}</span>
              <span v-if="block.title" class="faint entry__title">{{ block.title }}</span>
            </div>
            <button
              v-if="block.tentative"
              class="button button--ghost entry__action"
              @click="confirmBlock(block.id)"
            >
              Bestätigen
            </button>
            <button
              class="button button--ghost entry__action"
              :aria-label="`Block löschen: ${block.start}`"
              @click="schedule.deleteBlock(block.id)"
            >
              ×
            </button>
          </li>
        </ul>
      </div>
    </div>
  </section>

  <section class="card">
    <h2 class="card-title">Streaks</h2>
    <ul class="streak-list">
      <li>Lernen: <strong>{{ profile.focusStreak }}</strong> Tage</li>
      <li>Erholung: <strong>{{ profile.recoveryStreak }}</strong> Tage</li>
      <li>Zeit zu zweit: <strong>{{ profile.coupleStreak }}</strong> Tage</li>
    </ul>
  </section>
</template>

<style scoped>
h1 {
  margin-bottom: var(--space-4);
}

.card {
  margin-bottom: var(--space-4);
}

.goal-list {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

.goal {
  display: flex;
  align-items: center;
  gap: var(--space-3);
}

.goal__label {
  width: 130px;
  flex-shrink: 0;
}

.goal__bar {
  flex: 1;
  height: 8px;
  background: var(--color-bg);
  border-radius: 999px;
  overflow: hidden;
}

.goal__fill {
  height: 100%;
  background: var(--color-accent);
  border-radius: 999px;
  transition: width 0.3s ease;
}

.goal__count {
  font-variant-numeric: tabular-nums;
  font-size: var(--font-size-sm);
}

.week-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: var(--space-2);
  flex-wrap: wrap;
}

.week-head__actions {
  display: flex;
  gap: var(--space-2);
}

.block-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
  padding: var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-md);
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
  color: var(--color-text-muted);
}

.block-form__tentative input {
  min-height: 0;
  width: 18px;
  height: 18px;
  accent-color: var(--color-accent);
}

.week-grid {
  display: grid;
  grid-template-columns: 1fr;
  gap: var(--space-3);
  margin-top: var(--space-3);
}

@media (min-width: 768px) {
  .week-grid {
    grid-template-columns: repeat(7, 1fr);
  }
}

.day {
  border: 1px solid var(--color-border);
  border-radius: var(--radius-md);
  padding: var(--space-2);
  min-width: 0;
}

.day--today {
  border-color: var(--color-accent);
}

.day__head {
  display: flex;
  justify-content: space-between;
  font-weight: 600;
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-2);
}

.day__blocks {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

.entry {
  display: flex;
  align-items: flex-start;
  gap: var(--space-1);
  font-size: var(--font-size-sm);
}

.entry__check input {
  width: 18px;
  height: 18px;
  accent-color: var(--color-accent);
  margin-top: 2px;
}

.entry__main {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-width: 0;
}

.entry__time {
  font-variant-numeric: tabular-nums;
  color: var(--color-text-muted);
}

.entry__cat {
  font-weight: 600;
}

.entry__cat[data-cat='uni'] {
  color: var(--color-text);
}

.entry__cat[data-cat='job'] {
  color: var(--color-text-muted);
}

.entry__cat[data-cat='recovery'],
.entry__cat[data-cat='couple'] {
  color: var(--color-accent);
}

.entry__title {
  overflow: hidden;
  text-overflow: ellipsis;
}

.entry__action {
  min-height: 28px;
  padding: 0 var(--space-2);
  font-size: 12px;
}

.streak-list li {
  padding: var(--space-1) 0;
}
</style>
