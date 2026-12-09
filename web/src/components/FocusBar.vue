<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { useFocusStore } from '@/stores/focus'

const focus = useFocusStore()
const noteText = ref('')
const barEl = ref<HTMLElement | null>(null)

let observer: ResizeObserver | null = null

// The bar is fixed at the top. Pages need its real height as top padding,
// because it grows when the note form or note chips wrap into more rows.
onMounted(() => {
  const el = barEl.value
  if (el === null) return
  const update = () => {
    document.documentElement.style.setProperty('--focus-bar-h', `${el.offsetHeight}px`)
  }
  update()
  observer = new ResizeObserver(update)
  observer.observe(el)
})

onBeforeUnmount(() => {
  observer?.disconnect()
  document.documentElement.style.removeProperty('--focus-bar-h')
})

async function addNote(): Promise<void> {
  const text = noteText.value.trim()
  if (text === '') return
  await focus.addNote(text)
  noteText.value = ''
}
</script>

<template>
  <div ref="barEl" class="focus-bar" role="region" aria-label="Fokus-Timer">
    <template v-if="focus.session !== null">
      <div class="focus-bar__time num">
        {{ focus.formatElapsed(focus.displaySeconds) }}
      </div>
      <div class="focus-bar__meta">
        <span>{{ focus.config.focus.modes[focus.mode].focus }}/{{ focus.config.focus.modes[focus.mode].break }}</span>
        <span v-if="focus.isRoundComplete" class="focus-bar__flag">Runde voll</span>
        <span v-else-if="focus.isMiniReached" class="focus-bar__flag focus-bar__flag--yellow">Mini gesichert</span>
      </div>
      <form class="focus-bar__note" @submit.prevent="addNote">
        <input
          v-model="noteText"
          type="text"
          placeholder="Ablenkung? Kurz notieren …"
          aria-label="Ablenkung notieren"
        />
      </form>
      <button class="button focus-bar__stop" @click="focus.finish()">Beenden</button>
      <ul v-if="focus.openNotes.length > 0" class="focus-bar__notes">
        <li v-for="note in focus.openNotes" :key="note.id">
          <button class="focus-bar__note-item" @click="focus.resolveNote(note.id)">{{ note.text }}</button>
        </li>
      </ul>
    </template>

    <template v-else>
      <div class="focus-bar__time num focus-bar__time--break">
        {{ focus.formatElapsed(focus.breakRemainingSeconds) }}
      </div>
      <div class="focus-bar__meta">
        <span>Pause</span>
        <span class="focus-bar__flag">{{ focus.breakMinutes }} Minuten für dich</span>
      </div>
      <button class="button focus-bar__stop" @click="focus.skipBreak()">Pause überspringen</button>
    </template>
  </div>
</template>

<style scoped>
.focus-bar {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  z-index: 30;
  background: var(--ink);
  color: var(--bg);
  padding: var(--space-2) var(--space-4) calc(var(--space-2) + env(safe-area-inset-top));
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-3) var(--space-4);
}

.focus-bar__time {
  font-size: 28px;
  font-weight: 700;
  color: var(--red);
  font-variant-numeric: tabular-nums;
  line-height: 1;
}

.focus-bar__time--break {
  color: var(--yellow);
}

.focus-bar__meta {
  display: flex;
  flex-direction: column;
  gap: 1px;
  font-size: 12px;
  color: rgba(243, 241, 234, 0.7);
  min-width: 90px;
}

.focus-bar__flag {
  color: rgba(243, 241, 234, 0.9);
}

.focus-bar__flag--yellow {
  color: var(--yellow);
}

.focus-bar__note {
  flex: 1;
  min-width: 180px;
}

.focus-bar__note input {
  background: rgba(243, 241, 234, 0.08);
  border-color: rgba(243, 241, 234, 0.25);
  color: var(--bg);
  min-height: 40px;
  width: 100%;
}

.focus-bar__note input::placeholder {
  color: rgba(243, 241, 234, 0.45);
}

.focus-bar__stop {
  border-color: var(--bg);
  color: var(--bg);
  min-height: 40px;
}

.focus-bar__stop:hover {
  background: rgba(243, 241, 234, 0.12);
}

.focus-bar__notes {
  flex-basis: 100%;
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.focus-bar__note-item {
  background: transparent;
  border: 1px dotted rgba(243, 241, 234, 0.4);
  border-radius: var(--radius);
  color: rgba(243, 241, 234, 0.85);
  font-size: 12px;
  padding: 4px 10px;
  cursor: pointer;
  min-height: 0;
}

.focus-bar__note-item:hover {
  text-decoration: line-through;
  color: rgba(243, 241, 234, 0.5);
}

@media (max-width: 767px) {
  .focus-bar__meta {
    display: none;
  }
}
</style>
