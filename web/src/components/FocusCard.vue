<script setup lang="ts">
import { useFocusStore } from '@/stores/focus'

const focus = useFocusStore()
</script>

<template>
  <div>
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

    <button class="button button--action start-button" @click="focus.requestStart()">
      Fokus starten
    </button>
    <p class="faint hint">Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.</p>
  </div>
</template>

<style scoped>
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
</style>
