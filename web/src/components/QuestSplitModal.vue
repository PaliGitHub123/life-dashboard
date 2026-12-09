<script setup lang="ts">
import { computed, ref } from 'vue'
import type { Quest } from '@shared/types'
import { useQuestsStore } from '@/stores/quests'
import { useFocusStore } from '@/stores/focus'
import { useSplitPromptsStore } from '@/stores/splitPrompts'
import { canRefineFurther, splitSteps } from '@/rules/questSplit'

const props = defineProps<{ quest: Quest }>()
const emit = defineEmits<{ close: [] }>()

const quests = useQuestsStore()
const focus = useFocusStore()
const splitPromptsStore = useSplitPromptsStore()
const splitPrompts = computed(() => splitPromptsStore.prompts)
void splitPromptsStore.load()

const steps = ref<string[]>([])
const stepText = ref('')
const refinements = ref(0)
const editingFirst = ref(false)
const saving = ref(false)

const questionText = computed(() =>
  editingFirst.value
    ? splitPrompts.value.question2.smallerPrompt
    : steps.value.length === 0
      ? splitPrompts.value.question1.text
      : splitPrompts.value.question3.text,
)

const canAddStep = computed(() => steps.value.length < 1 + splitPrompts.value.question3.maxFollowUps)
const canRefineFirst = computed(() =>
  steps.value.length > 0 && canRefineFurther(refinements.value),
)
const canSubmitStep = computed(() => stepText.value.trim() !== '')

function addStep(): void {
  const text = stepText.value.trim()
  if (text === '') return
  if (editingFirst.value) {
    steps.value[0] = text
    editingFirst.value = false
  } else if (canAddStep.value) {
    steps.value.push(text)
  }
  stepText.value = ''
}

function refineFirst(): void {
  if (!canRefineFirst.value) return
  stepText.value = steps.value[0]
  editingFirst.value = true
  refinements.value++
}

function cancelRefinement(): void {
  stepText.value = ''
  editingFirst.value = false
}

function stepsToSave(): string[] {
  if (editingFirst.value) return [...steps.value]
  return splitSteps(steps.value[0] ?? stepText.value, [
    ...(steps.value.length > 0 ? steps.value.slice(1) : []),
    ...(steps.value.length > 0 && stepText.value.trim() !== '' ? [stepText.value] : []),
  ])
}

async function saveSplit(): Promise<void> {
  if (saving.value) return
  const result = stepsToSave()
  if (result.length === 0) return
  saving.value = true
  try {
    await quests.splitQuest(props.quest, result[0], result.slice(1))
  } finally {
    saving.value = false
  }
}

async function finish(): Promise<void> {
  await saveSplit()
  if (!saving.value && stepsToSave().length > 0) emit('close')
}

async function startMini(): Promise<void> {
  await saveSplit()
  if (saving.value || stepsToSave().length === 0) return
  await focus.start()
  emit('close')
}
</script>

<template>
  <div class="modal-backdrop" @click.self="emit('close')">
    <section class="modal" role="dialog" aria-modal="true" :aria-label="`Kleiner machen: ${quest.title}`">
      <header class="modal__head">
        <p class="modal__quest">{{ quest.title }}</p>
        <button class="modal__close" aria-label="Abbrechen, es wird nichts gespeichert" @click="emit('close')">
          ×
        </button>
      </header>

      <template v-if="!editingFirst && steps.length > 0">
        <ol class="modal__steps" aria-label="Deine Schritte">
          <li
            v-for="(step, index) in steps"
            :key="`${index}-${step}`"
            :class="{ 'modal__step--first': index === 0 }"
          >
            {{ step }}
          </li>
        </ol>
        <button
          v-if="canRefineFirst"
          type="button"
          class="button button--ghost modal__refine"
          @click="refineFirst"
        >
          Ersten Schritt noch kleiner machen
        </button>
      </template>

      <template v-if="editingFirst || canAddStep">
        <h2 class="modal__question">{{ questionText }}</h2>
        <input
          v-model="stepText"
          class="modal__input"
          type="text"
          maxlength="120"
          :aria-label="questionText"
          @keyup.enter="addStep"
        />
        <div v-if="steps.length === 0 && !editingFirst" class="modal__suggestions" role="group" aria-label="Vorschläge">
          <button
            v-for="suggestion in splitPrompts.question1.suggestions"
            :key="suggestion"
            type="button"
            class="button button--ghost modal__suggestion"
            @click="stepText = suggestion"
          >
            {{ suggestion }}
          </button>
        </div>
        <div class="modal__actions">
          <button
            type="button"
            class="button button--primary"
            :disabled="!canSubmitStep || (!editingFirst && !canAddStep) || saving"
            @click="addStep"
          >
            {{ editingFirst ? 'Ersten Schritt übernehmen' : steps.length === 0 ? 'Ersten Schritt hinzufügen' : 'Schritt hinzufügen' }}
          </button>
          <button
            v-if="editingFirst"
            type="button"
            class="button button--ghost"
            :disabled="saving"
            @click="cancelRefinement"
          >
            Abbrechen
          </button>
        </div>
      </template>

      <p v-if="steps.length === 1 + splitPrompts.question3.maxFollowUps && !editingFirst" class="modal__limit">
        Du kannst bis zu {{ 1 + splitPrompts.question3.maxFollowUps }} Schritte festhalten.
      </p>
      <div v-if="steps.length > 0 && !editingFirst" class="modal__actions">
        <button type="button" class="button button--action" :disabled="saving" @click="startMini">
          {{ splitPrompts.result.start }}
        </button>
        <button type="button" class="button button--ghost" :disabled="saving" @click="finish">
          {{ splitPrompts.result.done }}
        </button>
      </div>
      <template v-if="steps.length === 0 && !editingFirst">
        <div class="modal__actions">
          <button type="button" class="button button--ghost" @click="emit('close')">
            Abbrechen
          </button>
        </div>
      </template>
    </section>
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

/* Bottom sheet on mobile, centered on desktop. */
@media (max-width: 767px) {
  .modal-backdrop {
    place-items: end center;
    padding: 0;
  }

  .modal {
    max-width: none;
    border-left: 0;
    border-right: 0;
    border-bottom: 0;
  }
}

.modal__head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--space-2);
}

.modal__close {
  flex: none;
  width: 44px;
  height: 44px;
  margin: -8px -8px -8px 0;
  border: 0;
  background: none;
  color: var(--ink-2);
  font-size: var(--font-size-lg);
  cursor: pointer;
}

.modal__close:hover {
  color: var(--ink);
}

.modal__quest {
  color: var(--ink-2);
  font-size: var(--font-size-sm);
  overflow-wrap: anywhere;
}

.modal__question {
  font-size: var(--font-size-lg);
}

.modal__input {
  font-size: var(--font-size-lg);
}

.modal__suggestions {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.modal__suggestion {
  flex: none;
}

.modal__limit {
  margin: 0;
  color: var(--ink-2);
  font-size: var(--font-size-sm);
}

.modal__steps {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
  margin: 0;
  padding: 0;
  list-style: none;
}

.modal__step--first {
  font-weight: 600;
}

.modal__refine {
  align-self: flex-start;
}

.modal__actions {
  display: flex;
  gap: var(--space-2);
}

.modal__actions .button {
  flex: 1;
}
</style>
