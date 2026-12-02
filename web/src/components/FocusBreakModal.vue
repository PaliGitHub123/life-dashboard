<script setup lang="ts">
import { useFocusStore } from '@/stores/focus'

const focus = useFocusStore()
</script>

<template>
  <div class="modal-backdrop">
    <div class="modal" role="dialog" aria-modal="true" aria-labelledby="break-title">
      <template v-if="focus.roundComplete">
        <h2 id="break-title" class="modal__title">Zeit für eine Pause</h2>
        <p class="modal__text">
          Die {{ focus.config.focus.modes[focus.mode].focus }} Minuten sind um. Mach jetzt eine
          kurze Pause — danach bist du für die nächste Runde fit.
        </p>
        <div class="modal__actions">
          <button class="button button--action" @click="focus.startBreak()">
            Pause starten ({{ focus.breakMinutes }} Min)
          </button>
          <button class="button button--ghost" @click="focus.dismissRoundComplete()">
            Später
          </button>
        </div>
      </template>

      <template v-else>
        <h2 id="break-title" class="modal__title">Pause vorbei</h2>
        <p class="modal__text">Bereit für die nächste Runde?</p>
        <div class="modal__actions">
          <button class="button button--action" @click="focus.requestStart()">Fokus starten</button>
          <button class="button button--ghost" @click="focus.dismissBreakEnded()">
            Schließen
          </button>
        </div>
      </template>
    </div>
  </div>
</template>

<style scoped>
.modal-backdrop {
  position: fixed;
  inset: 0;
  z-index: 40;
  background: rgba(19, 19, 17, 0.35);
  display: grid;
  place-items: center;
  padding: var(--space-4);
}

.modal {
  background: var(--bg);
  border: 1.5px solid var(--ink);
  border-radius: var(--radius);
  max-width: 380px;
  width: 100%;
  padding: var(--space-5);
}

.modal__title {
  font-size: var(--font-size-lg);
  margin-bottom: var(--space-2);
}

.modal__text {
  color: var(--ink-2);
  margin-bottom: var(--space-4);
}

.modal__actions {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

.modal__actions .button {
  width: 100%;
}
</style>
