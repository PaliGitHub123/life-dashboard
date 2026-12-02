<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useFocusStore } from '@/stores/focus'
import { getSetting, setSetting } from '@/db/seed'
import { addDays, dateKey } from '@/rules/dates'

const focus = useFocusStore()

const today = dateKey(new Date())
const tomorrow = addDays(today, 1)

/** Task planned for tomorrow; appears as today's banner the next day. */
const firstTask = ref<string | null>(null)
const draftTask = ref('')

onMounted(async () => {
  const stored = await getSetting<{ date: string; text: string } | null>('firstTask')
  if (stored !== null && stored !== undefined) {
    if (stored.date === today) firstTask.value = stored.text
    if (stored.date === tomorrow) draftTask.value = stored.text
  }
})

async function saveTaskForTomorrow(): Promise<void> {
  const text = draftTask.value.trim()
  await setSetting('firstTask', text === '' ? null : { date: tomorrow, text })
}
</script>

<template>
  <div>
    <p v-if="firstTask" class="first-task">
      Erste Aufgabe: <strong>{{ firstTask }}</strong>
    </p>

    <div class="mode-row" role="radiogroup" aria-label="Fokusdauer">
      <button
        v-for="(value, id) in focus.config.focus.modes"
        :key="id"
        class="button mode-chip num"
        :class="{ 'mode-chip--active': focus.mode === id }"
        role="radio"
        :aria-checked="focus.mode === id"
        @click="focus.mode = id"
      >
        {{ value.focus }}/{{ value.break }}
      </button>
    </div>

    <button class="button button--action start-button" @click="focus.start()">
      Fokus starten
    </button>
    <p class="faint hint">Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.</p>

    <div class="tomorrow">
      <label class="tomorrow__label" for="first-task-input">Erste Aufgabe für morgen</label>
      <input
        id="first-task-input"
        v-model="draftTask"
        type="text"
        placeholder="Übungsblatt 3, Aufgabe 1"
        @change="saveTaskForTomorrow"
      />
    </div>
  </div>
</template>

<style scoped>
.first-task {
  margin-bottom: var(--space-3);
  font-size: var(--font-size-lg);
  font-family: var(--font-display);
}

.mode-row {
  display: flex;
  gap: var(--space-2);
  margin-bottom: var(--space-3);
}

.mode-chip {
  min-height: 36px;
}

.mode-chip--active {
  border-color: var(--red);
  color: var(--red);
  font-weight: 600;
}

.start-button {
  min-height: 52px;
  width: 100%;
  font-size: var(--font-size-lg);
}

.hint {
  margin-top: var(--space-2);
  font-size: var(--font-size-sm);
  text-align: center;
}

.tomorrow {
  margin-top: var(--space-4);
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

.tomorrow__label {
  font-size: var(--font-size-sm);
  color: var(--ink-2);
}
</style>
