<script setup lang="ts">
import { computed, ref } from 'vue'
import { useFocusStore } from '@/stores/focus'

const focus = useFocusStore()
const checkedReminders = ref<boolean[]>([])
const allRemindersChecked = computed(
  () =>
    focus.reminders.length > 0 &&
    focus.reminders.every((_, index) => checkedReminders.value[index] === true),
)
</script>

<template>
  <div class="modal-backdrop">
    <div class="modal" role="dialog" aria-modal="true" aria-labelledby="start-title">
      <h2 id="start-title" class="modal__title">Kurz bereit machen</h2>
      <p class="modal__text">Ein kleiner Moment zum Ankommen – hake ab, was dir hilft.</p>

      <div v-if="focus.reminders.length > 0" class="start-reminders">
        <label v-for="(reminder, index) in focus.reminders" :key="`${index}-${reminder}`" class="start-reminder">
          <input v-model="checkedReminders[index]" type="checkbox" />
          <span>{{ reminder }}</span>
        </label>
      </div>

      <div class="modal__actions">
        <button
          class="button button--action"
          :disabled="!allRemindersChecked"
          @click="focus.start()"
        >
          Fokus starten
        </button>
        <button class="button button--ghost" @click="focus.dismissStartPrompt()">
          Später
        </button>
      </div>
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

.start-reminders {
  display: grid;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
}

.start-reminder {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  min-height: 44px;
  cursor: pointer;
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
