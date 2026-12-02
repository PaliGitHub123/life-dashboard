<script setup lang="ts">
import { ref } from 'vue'
import { useFocusStore } from '@/stores/focus'
import { getSetting, setSetting } from '@/db/seed'
import { onMounted } from 'vue'
import { addDays, dateKey } from '@/rules/dates'

const focus = useFocusStore()

const today = dateKey(new Date())
const tomorrow = addDays(today, 1)

const firstTask = ref<string | null>(null)
const draftTask = ref('')

onMounted(async () => {
  const stored = await getSetting<{ date: string; text: string }>('firstTask')
  if (stored !== undefined && stored.date === today) {
    firstTask.value = stored.text
  }
  const planned = await getSetting<{ date: string; text: string } | null>('firstTaskDraft')
  if (planned !== null && planned !== undefined && planned.date === tomorrow) {
    draftTask.value = planned.text
  }
})

async function saveTaskForTomorrow(): Promise<void> {
  const text = draftTask.value.trim()
  await setSetting('firstTaskDraft', text === '' ? null : { date: tomorrow, text })
}

async function acceptTask(): Promise<void> {
  const stored = await getSetting<{ date: string; text: string } | null>('firstTaskDraft')
  if (stored !== null && stored !== undefined && stored.date === tomorrow) {
    await setSetting('firstTask', { date: today, text: stored.text })
    firstTask.value = stored.text
    draftTask.value = ''
    await setSetting('firstTaskDraft', null)
  }
}

const noteText = ref('')

async function addNote(): Promise<void> {
  const text = noteText.value.trim()
  if (text === '') return
  await focus.addNote(text)
  noteText.value = ''
}
</script>

<template>
  <section class="card">
    <h2 class="card-title">Fokus</h2>

    <p v-if="firstTask" class="first-task">
      Erste Aufgabe heute: <strong>{{ firstTask }}</strong>
    </p>

    <template v-if="focus.session === null">
      <div class="mode-row" role="radiogroup" aria-label="Fokusdauer">
        <button
          v-for="(value, id) in focus.config.focus.modes"
          :key="id"
          class="button mode-chip"
          :class="{ 'mode-chip--active': focus.mode === id }"
          role="radio"
          :aria-checked="focus.mode === id"
          @click="focus.mode = id"
        >
          {{ value.focus }}/{{ value.break }}
        </button>
      </div>

      <button class="button button--primary start-button" @click="focus.start()">
        Fokus starten
      </button>
      <p class="faint hint">Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.</p>

      <div class="tomorrow">
        <label class="muted" for="first-task-input">Erste Aufgabe für morgen</label>
        <div class="tomorrow-row">
          <input
            id="first-task-input"
            v-model="draftTask"
            type="text"
            placeholder="Übungsblatt 3, Aufgabe 1"
            @change="saveTaskForTomorrow"
          />
          <button
            v-if="draftTask.trim() !== ''"
            class="button"
            aria-label="Für morgen festlegen"
            @click="acceptTask"
          >
            Festlegen
          </button>
        </div>
      </div>
    </template>

    <template v-else>
      <div class="timer">
        <span class="timer__time">{{ focus.formatElapsed(focus.elapsedSeconds) }}</span>
        <span class="timer__mode muted">
          {{ focus.config.focus.modes[focus.mode].focus }}/{{ focus.config.focus.modes[focus.mode].break }}-Modus
          <template v-if="focus.isRoundComplete">· Runde voll</template>
          <template v-else-if="focus.isMiniReached">· Mini-Start gesichert</template>
        </span>
      </div>

      <button class="button button--primary start-button" @click="focus.finish()">
        Fokus beenden
      </button>

      <div class="distraction">
        <label class="muted" for="distraction-input">Ablenkungszettel</label>
        <div class="distraction-row">
          <input
            id="distraction-input"
            v-model="noteText"
            type="text"
            placeholder="Womit abgelenkt? Kurz notieren …"
            @keyup.enter="addNote"
          />
        </div>
        <ul v-if="focus.openNotes.length > 0" class="note-list">
          <li v-for="note in focus.openNotes" :key="note.id" class="note">
            <span>{{ note.text }}</span>
            <button class="button button--ghost" aria-label="Erledigt" @click="focus.resolveNote(note.id)">
              ✓
            </button>
          </li>
        </ul>
      </div>
    </template>
  </section>
</template>

<style scoped>
.mode-row {
  display: flex;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
}

.mode-chip--active {
  border-color: var(--color-accent);
  color: var(--color-accent);
  background: var(--color-accent-soft);
}

.start-button {
  width: 100%;
  font-size: var(--font-size-lg);
}

.hint {
  margin-top: var(--space-2);
  font-size: var(--font-size-sm);
  text-align: center;
}

.first-task {
  margin-bottom: var(--space-3);
}

.tomorrow,
.distraction {
  margin-top: var(--space-5);
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

.tomorrow-row,
.distraction-row {
  display: flex;
  gap: var(--space-2);
}

.tomorrow-row input,
.distraction-row input {
  flex: 1;
  min-width: 0;
}

.timer {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-1);
  margin-bottom: var(--space-4);
}

.timer__time {
  font-size: 56px;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  letter-spacing: 0.02em;
}

.timer__mode {
  font-size: var(--font-size-sm);
}

.note-list {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

.note {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-2);
  background: var(--color-bg);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-md);
  padding: var(--space-2) var(--space-3);
  font-size: var(--font-size-sm);
}
</style>
