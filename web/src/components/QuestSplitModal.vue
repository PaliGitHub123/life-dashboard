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

type Phase = 'input' | 'duration' | 'after' | 'result'

const phase = ref<Phase>('input')
const stepText = ref('')
const refinements = ref(0)
const followUps = ref<string[]>([])
const followUpText = ref('')
const saving = ref(false)

const questionText = computed(() =>
  phase.value === 'input' && refinements.value > 0
    ? splitPrompts.value.question2.smallerPrompt
    : splitPrompts.value.question1.text,
)

const canAddFollowUp = computed(() => followUps.value.length < splitPrompts.value.question3.maxFollowUps)
const followUpInputDisabled = computed(() => phase.value === 'after' && !canAddFollowUp.value)

async function submitFirstStep(): Promise<void> {
  if (stepText.value.trim() === '') return
  phase.value = 'duration'
}

function adoptStep(): void {
  phase.value = 'duration'
}

async function refineSmaller(): Promise<void> {
  if (!canRefineFurther(refinements.value)) {
    adoptStep()
    return
  }
  refinements.value++
  phase.value = 'input'
}

async function finishInput(): Promise<void> {
  if (saving.value) return
  saving.value = true
  await quests.splitQuest(props.quest, stepText.value, followUps.value)
  phase.value = 'result'
  saving.value = false
}

function addFollowUp(): void {
  const text = followUpText.value.trim()
  if (text === '' || !canAddFollowUp.value) return
  followUps.value = [...followUps.value, text]
  followUpText.value = ''
}

/** Skips the follow-up question and saves the split. */
async function skipFollowUps(): Promise<void> {
  await finishInput()
}

function startMini(): void {
  void focus.start()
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

      <template v-if="phase === 'input'">
        <h2 class="modal__question">{{ questionText }}</h2>
        <input
          v-model="stepText"
          class="modal__input"
          type="text"
          maxlength="120"
          :aria-label="questionText"
          @keyup.enter="submitFirstStep"
        />
        <div class="modal__suggestions" role="group" aria-label="Vorschläge">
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
            :disabled="stepText.trim() === ''"
            @click="submitFirstStep"
          >
            Weiter
          </button>
        </div>
      </template>

      <template v-else-if="phase === 'duration'">
        <h2 class="modal__question">{{ splitPrompts.question2.text }}</h2>
        <p class="modal__step-preview">{{ stepText }}</p>
        <div class="modal__actions">
          <button
            type="button"
            class="button button--primary"
            :disabled="saving"
            @click="phase = 'after'"
          >
            {{ splitPrompts.question2.yes }}
          </button>
          <button
            v-if="canRefineFurther(refinements)"
            type="button"
            class="button button--ghost"
            @click="refineSmaller"
          >
            {{ splitPrompts.question2.smaller }}
          </button>
        </div>
      </template>

      <template v-else-if="phase === 'after'">
        <h2 class="modal__question">{{ splitPrompts.question3.text }}</h2>
        <input
          v-model="followUpText"
          class="modal__input"
          type="text"
          maxlength="120"
          :aria-label="splitPrompts.question3.text"
          :disabled="followUpInputDisabled"
          @keyup.enter="addFollowUp"
        />
        <ul v-if="followUps.length > 0" class="modal__followups">
          <li v-for="followUp in followUps" :key="followUp">{{ followUp }}</li>
        </ul>
        <div class="modal__actions">
          <button
            type="button"
            class="button button--primary"
            :disabled="canAddFollowUp ? followUpText.trim() === '' : saving"
            @click="canAddFollowUp ? addFollowUp() : finishInput()"
          >
            {{ canAddFollowUp ? 'Weiter' : splitPrompts.result.done }}
          </button>
          <button type="button" class="button button--ghost" :disabled="saving" @click="skipFollowUps">
            {{ splitPrompts.question3.skip }}
          </button>
        </div>
      </template>

      <template v-else>
        <h2 class="modal__question">{{ splitPrompts.result.title }}</h2>
        <ol class="modal__steps">
          <li v-for="(step, index) in splitSteps(stepText, followUps)" :key="step" :class="{ 'modal__step--first': index === 0 }">
            {{ step }}
          </li>
        </ol>
        <div class="modal__actions">
          <button type="button" class="button button--action" @click="startMini">
            {{ splitPrompts.result.start }}
          </button>
          <button type="button" class="button button--ghost" @click="emit('close')">
            {{ splitPrompts.result.done }}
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

.modal__step-preview {
  color: var(--ink-2);
  overflow-wrap: anywhere;
}

.modal__followups {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
  margin: 0;
  padding: 0;
  list-style: none;
  color: var(--ink-2);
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

.modal__actions {
  display: flex;
  gap: var(--space-2);
}

.modal__actions .button {
  flex: 1;
}
</style>
