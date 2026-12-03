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
const size = ref<QuestSize>('medium')
const dueDate = ref('')
const categoryId = ref<string | null>(null)
const sizeLabels: Record<QuestSize, string> = { small: 'klein', medium: 'mittel', large: 'groß' }

watch(
  () => props.quest,
  (quest) => {
    title.value = quest.title
    size.value = quest.size
    dueDate.value = quest.dueDate ?? ''
    categoryId.value = quest.categoryId ?? null
  },
  { immediate: true },
)

function save(): void {
  const trimmed = title.value.trim()
  if (trimmed === '') return
  emit('save', {
    title: trimmed,
    size: size.value,
    dueDate: dueDate.value || null,
    categoryId: categoryId.value,
  })
}
</script>

<template>
  <div class="modal-backdrop" @click.self="emit('close')">
    <form class="modal" role="dialog" aria-modal="true" aria-labelledby="quest-edit-title" @submit.prevent="save">
      <h2 id="quest-edit-title" class="modal__title">Quest bearbeiten</h2>
      <label class="field">
        <span>Titel</span>
        <input v-model="title" type="text" maxlength="160" aria-label="Quest-Titel bearbeiten" required />
      </label>
      <fieldset class="size-field">
        <legend>Größe</legend>
        <div class="size-row" role="radiogroup" aria-label="Quest-Größe bearbeiten">
          <button
            v-for="questSize in ['small', 'medium', 'large'] as const"
            :key="questSize"
            type="button"
            class="button size-chip"
            :class="{ 'size-chip--active': size === questSize }"
            role="radio"
            :aria-checked="size === questSize"
            @click="size = questSize"
          >
            {{ sizeLabels[questSize] }}
          </button>
        </div>
      </fieldset>
      <label class="field">
        <span>Fällig am</span>
        <input v-model="dueDate" type="date" aria-label="Quest-Fälligkeit bearbeiten" />
      </label>
      <label class="field">
        <span>Kategorie</span>
        <select v-model="categoryId" aria-label="Quest-Kategorie bearbeiten">
          <option :value="null">Ohne Kategorie</option>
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

.field > span,
.size-field legend {
  color: var(--ink-2);
  font-size: var(--font-size-sm);
}

.size-field {
  margin: 0;
  padding: 0;
  border: 0;
}

.size-row {
  display: flex;
  gap: var(--space-2);
  margin-top: var(--space-1);
}

.size-chip {
  flex: 1;
}

.size-chip--active {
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
