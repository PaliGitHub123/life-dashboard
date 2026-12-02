<script setup lang="ts">
import { onMounted, ref } from 'vue'
import type { Quest, QuestSize } from '@shared/types'
import { useQuestsStore } from '@/stores/quests'
import { useProfileStore } from '@/stores/profile'
import { dateKey } from '@/rules/dates'

const quests = useQuestsStore()
const profile = useProfileStore()

onMounted(() => {
  void quests.load()
  void profile.refresh()
})

const title = ref('')
const size = ref<QuestSize>('medium')
const dueDate = ref('')
const expanded = ref<Set<string>>(new Set())
const stepDrafts = ref<Record<string, string>>({})

const sizeLabels: Record<QuestSize, string> = { small: 'klein', medium: 'mittel', large: 'groß' }
const xpForSize: Record<QuestSize, number> = {
  small: profile.config.xp.questSmall,
  medium: profile.config.xp.questMedium,
  large: profile.config.xp.questLarge,
}

async function addQuest(): Promise<void> {
  const trimmed = title.value.trim()
  if (trimmed === '') return
  await quests.addQuest({ title: trimmed, size: size.value, dueDate: dueDate.value === '' ? null : dueDate.value })
  title.value = ''
  dueDate.value = ''
}

function toggleExpanded(id: string): void {
  const next = new Set(expanded.value)
  if (next.has(id)) next.delete(id)
  else next.add(id)
  expanded.value = next
}

async function addStep(questId: string): Promise<void> {
  const draft = (stepDrafts.value[questId] ?? '').trim()
  if (draft === '') return
  await quests.addStep(questId, draft)
  stepDrafts.value = { ...stepDrafts.value, [questId]: '' }
}

async function complete(quest: Quest): Promise<void> {
  await quests.completeQuest(quest)
  await profile.refresh()
}

async function remove(quest: Quest): Promise<void> {
  await quests.deleteQuest(quest)
}

function dueLabel(quest: Quest): string {
  if (quest.dueDate === null) return ''
  return quest.dueDate === dateKey(new Date()) ? 'heute' : quest.dueDate
}
</script>

<template>
  <h1>Quests</h1>

  <section class="card">
    <h2 class="card-title">Neue Quest</h2>
    <form class="add-form" @submit.prevent="addQuest">
      <input
        v-model="title"
        type="text"
        placeholder="Übungsblatt 3, Aufgabe 1"
        aria-label="Quest-Titel"
      />
      <div class="add-form__row">
        <div class="size-row" role="radiogroup" aria-label="Größe">
          <button
            v-for="questSize in ['small', 'medium', 'large'] as const"
            :key="questSize"
            type="button"
            class="button mode-chip"
            :class="{ 'mode-chip--active': size === questSize }"
            role="radio"
            :aria-checked="size === questSize"
            @click="size = questSize"
          >
            {{ sizeLabels[questSize] }} +{{ xpForSize[questSize] }}
          </button>
        </div>
        <input v-model="dueDate" type="date" aria-label="Fällig am" class="date-input" />
        <button type="submit" class="button button--primary">Anlegen</button>
      </div>
    </form>
  </section>

  <section class="card">
    <h2 class="card-title">Offen ({{ quests.openQuests.length }})</h2>
    <ul v-if="quests.openQuests.length > 0" class="quest-list">
      <li v-for="quest in quests.openQuests" :key="quest.id" class="quest">
        <div class="quest__head">
          <button
            class="button button--ghost quest__expand"
            :aria-expanded="expanded.has(quest.id)"
            @click="toggleExpanded(quest.id)"
          >
            <span class="quest__title">
              {{ quest.title }}
              <span v-if="dueLabel(quest)" class="faint">· {{ dueLabel(quest) }}</span>
            </span>
            <span class="accent quest__xp">+{{ xpForSize[quest.size] }} XP</span>
          </button>
        </div>

        <div v-if="expanded.has(quest.id)" class="quest__body">
          <ul class="step-list">
            <li v-for="step in quests.stepsFor(quest.id)" :key="step.id" class="step">
              <label class="step__label">
                <input
                  type="checkbox"
                  :checked="step.done"
                  :aria-label="`Schritt erledigt: ${step.title}`"
                  @change="quests.toggleStep(step)"
                />
                <span :class="{ 'step__done': step.done }">{{ step.title }}</span>
              </label>
            </li>
          </ul>
          <div class="step-add">
            <input
              v-model="stepDrafts[quest.id]"
              type="text"
              placeholder="Kleiner Schritt …"
              :aria-label="`Schritt hinzufügen zu ${quest.title}`"
              @keyup.enter="addStep(quest.id)"
            />
            <button class="button" @click="addStep(quest.id)">Schritt</button>
          </div>
          <div class="quest__actions">
            <button class="button button--primary" @click="complete(quest)">Abschließen</button>
            <button class="button button--ghost" @click="remove(quest)">Löschen</button>
          </div>
        </div>
      </li>
    </ul>
    <p v-else class="muted">Alle Quests erledigt. Neue anlegen oder einen gemütlichen Abend machen.</p>
  </section>

  <section v-if="quests.completedQuests.length > 0" class="card">
    <h2 class="card-title">Erledigt</h2>
    <ul class="quest-list">
      <li v-for="quest in quests.completedQuests" :key="quest.id" class="quest quest--done">
        {{ quest.title }}
      </li>
    </ul>
  </section>
</template>

<style scoped>
h1 {
  margin-bottom: var(--space-4);
}

.card {
  margin-bottom: var(--space-4);
}

.add-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

.add-form__row {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.size-row {
  display: flex;
  gap: var(--space-2);
  flex: 1;
}

.mode-chip--active {
  border-color: var(--color-accent);
  color: var(--color-accent);
  background: var(--color-accent-soft);
}

.date-input {
  min-width: 0;
}

.quest-list {
  display: flex;
  flex-direction: column;
}

.quest {
  border-bottom: 1px solid var(--color-border);
  padding: var(--space-1) 0;
}

.quest:last-child {
  border-bottom: none;
}

.quest__expand {
  width: 100%;
  justify-content: space-between;
  text-align: left;
  min-height: 44px;
}

.quest__title {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.quest__xp {
  white-space: nowrap;
  font-size: var(--font-size-sm);
}

.quest__body {
  padding: var(--space-2) 0 var(--space-3);
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

.step-list {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}

.step__label {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  min-height: 44px;
  cursor: pointer;
}

.step__label input {
  width: 20px;
  height: 20px;
  accent-color: var(--color-accent);
  flex-shrink: 0;
}

.step__done {
  color: var(--color-text-faint);
  text-decoration: line-through;
}

.step-add {
  display: flex;
  gap: var(--space-2);
}

.step-add input {
  flex: 1;
  min-width: 0;
}

.quest__actions {
  display: flex;
  gap: var(--space-2);
}

.quest--done {
  color: var(--color-text-faint);
  padding: var(--space-2) 0;
}
</style>
