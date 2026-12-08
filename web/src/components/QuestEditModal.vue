<script setup lang="ts">
import { ref, watch } from 'vue'
import type { Quest, QuestSize } from '@shared/types'
import { useQuestsStore } from '@/stores/quests'

const props = defineProps<{ quest: Quest }>()
const emit = defineEmits<{
  save: [input: { title: string; size: QuestSize; dueDate: string | null; categoryId: string | null }]
  close: []
}>()

const quests = useQuestsStore()
const title = ref('')
const categoryId = ref<string | null>(null)

watch(
  () => props.quest,
  (quest) => {
    title.value = quest.title
    categoryId.value = quest.categoryId ?? null
  },
  { immediate: true },
)

function save(): void {
  const trimmed = title.value.trim()
  if (trimmed === '') return
  emit('save', {
    title: trimmed,
    size: props.quest.size,
    dueDate: props.quest.dueDate,
    categoryId: categoryId.value,
  })
}
</script>

<template>
  <div class="modal-backdrop" @click.self="emit('close')">
    <form class="modal" role="dialog" aria-modal="true" aria-labelledby="quest-edit-title" @submit.prevent="save">
      <h2 id="quest-edit-title" class="modal__title">To-do bearbeiten</h2>
      <label class="field">
        <span>Titel</span>
        <input v-model="title" type="text" maxlength="160" aria-label="To-do-Titel bearbeiten" required />
      </label>
      <label class="field">
        <span>Kategorie</span>
        <select v-model="categoryId" aria-label="To-do-Kategorie bearbeiten">
          <option :value="null">To-dos</option>
          <option v-for="category in quests.categories" :key="category.id" :value="category.id">
            {{ category.name }}
          </option>
        </select>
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

.field > span {
  color: var(--ink-2);
  font-size: var(--font-size-sm);
}

.modal__actions {
  display: flex;
  gap: var(--space-2);
}

.modal__actions .button {
  flex: 1;
}
</style>
