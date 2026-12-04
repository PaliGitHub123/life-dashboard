<script setup lang="ts">
import { ref, watch } from 'vue'
import type { Habit } from '@shared/types'

const props = defineProps<{ habit: Habit }>()
const emit = defineEmits<{
  save: [input: { name: string; type: Habit['type']; weekdays: number[]; targetPerWeek: number }]
  close: []
}>()

const name = ref('')
const type = ref<Habit['type']>('weekdays')
const weekdays = ref<number[]>([1, 3, 5])
const target = ref(4)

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

const ALL_WEEKDAYS = [1, 2, 3, 4, 5, 6, 0]

function toggleWeekday(day: number): void {
  const next = new Set(weekdays.value)
  if (next.has(day)) next.delete(day)
  else next.add(day)
  weekdays.value = [...next]
}

function toggleAllWeekdays(): void {
  weekdays.value = weekdays.value.length === 7 ? [] : [...ALL_WEEKDAYS]
}

watch(
  () => props.habit,
  (habit) => {
    name.value = habit.name
    type.value = habit.type
    weekdays.value = [...habit.weekdays]
    target.value = habit.targetPerWeek
  },
  { immediate: true },
)

function save(): void {
  const trimmed = name.value.trim()
  if (trimmed === '') return
  if (type.value === 'weekdays' && weekdays.value.length === 0) return
  emit('save', {
    name: trimmed,
    type: type.value,
    weekdays: type.value === 'weekdays' ? [...weekdays.value] : [],
    targetPerWeek: type.value === 'weeklyTarget' ? target.value : 0,
  })
}
</script>

<template>
  <div class="modal-backdrop" @click.self="emit('close')">
    <form class="modal" role="dialog" aria-modal="true" aria-labelledby="habit-edit-title" @submit.prevent="save">
      <h2 id="habit-edit-title" class="modal__title">Habit bearbeiten</h2>
      <label class="field">
        <span>Name</span>
        <input v-model="name" type="text" maxlength="80" aria-label="Habit-Name bearbeiten" required />
      </label>
      <fieldset class="type-field">
        <legend>Typ</legend>
        <div class="type-row" role="radiogroup" aria-label="Habit-Typ bearbeiten">
          <label class="type-radio">
            <input v-model="type" type="radio" value="weekdays" name="habit-edit-type" />
            <span>Feste Tage</span>
          </label>
          <label class="type-radio">
            <input v-model="type" type="radio" value="weeklyTarget" name="habit-edit-type" />
            <span>Wochenziel</span>
          </label>
        </div>
      </fieldset>
      <div v-if="type === 'weekdays'" class="weekday-row">
        <button
          type="button"
          class="button weekday-chip"
          :class="{ 'weekday-chip--active': weekdays.length === 7 }"
          aria-label="Alle Wochentage auswählen"
          @click="toggleAllWeekdays"
        >
          {{ weekdays.length === 7 ? 'Keine' : 'Alle' }}
        </button>
        <button
          v-for="day in weekdayChoices"
          :key="day.value"
          type="button"
          class="button weekday-chip"
          :class="{ 'weekday-chip--active': weekdays.includes(day.value) }"
          :aria-pressed="weekdays.includes(day.value)"
          @click="toggleWeekday(day.value)"
        >
          {{ day.label }}
        </button>
      </div>
      <label v-else class="field">
        <span>Ziel pro Woche</span>
        <input v-model.number="target" type="number" min="1" max="7" class="num" aria-label="Wochenziel bearbeiten" />
      </label>
      <div class="modal__actions">
        <button type="submit" class="button button--primary">Speichern</button>
        <button type="button" class="button button--ghost" @click="emit('close')">Abbrechen</button>
      </div>
    </form>
  </div>
</template>

<style scoped>
.modal-backdrop {
  position: fixed;
  inset: 0;
  z-index: 50;
  display: grid;
  place-items: center;
  padding: var(--space-4);
  background: rgba(19, 19, 17, 0.45);
}

.modal {
  display: flex;
  flex-direction: column;
  gap: var(--space-4);
  width: 100%;
  max-width: 420px;
  padding: var(--space-5);
  background: var(--bg);
  border: 1.5px solid var(--ink);
  border-radius: var(--radius);
}

.modal__title {
  font-size: var(--font-size-lg);
}

.field {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}

.field > span,
.type-field legend {
  color: var(--ink-2);
  font-size: var(--font-size-sm);
}

.type-field {
  margin: 0;
  padding: 0;
  border: 0;
}

.type-row {
  display: flex;
  gap: var(--space-3);
  margin-top: var(--space-1);
}

.type-radio {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  min-height: 44px;
}

.type-radio input {
  width: 18px;
  height: 18px;
}

.weekday-row {
  display: grid;
  grid-template-columns: repeat(8, minmax(0, 1fr));
  gap: var(--space-2);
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

.modal__actions {
  display: flex;
  gap: var(--space-2);
}

.modal__actions .button {
  flex: 1;
}
</style>
