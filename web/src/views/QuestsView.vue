<script setup lang="ts">
import { onMounted, ref } from 'vue'
import type { Quest, QuestSize } from '@shared/types'
import { useQuestsStore } from '@/stores/quests'
import { useProfileStore } from '@/stores/profile'
import { dateKey } from '@/rules/dates'
import PencilIcon from '@/components/PencilIcon.vue'
import QuestEditModal from '@/components/QuestEditModal.vue'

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
const editingQuest = ref<Quest | null>(null)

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

async function saveQuest(input: { title: string; size: QuestSize; dueDate: string | null }): Promise<void> {
  if (editingQuest.value === null) return
  await quests.updateQuest(editingQuest.value, input)
  editingQuest.value = null
}

function dueLabel(quest: Quest): string {
  if (quest.dueDate === null) return ''
  return quest.dueDate === dateKey(new Date()) ? 'heute' : quest.dueDate
}
</script>

<template>
  <QuestEditModal
    v-if="editingQuest"
    :quest="editingQuest"
    @save="saveQuest"
    @close="editingQuest = null"
  />
  <h1>Quests</h1>

  <section class="section" aria-label="Neue Quest">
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
            class="button size-chip"
            :class="{ 'size-chip--active': size === questSize }"
            role="radio"
            :aria-checked="size === questSize"
            @click="size = questSize"
          >
            {{ sizeLabels[questSize] }} <span class="num">+{{ xpForSize[questSize] }}</span>
          </button>
        </div>
        <input v-model="dueDate" type="date" aria-label="Fällig am" class="date-input" />
        <button type="submit" class="button button--primary">Anlegen</button>
      </div>
    </form>
  </section>

  <section class="section" aria-label="Offene Quests">
    <h2>Offen ({{ quests.openQuests.length }})</h2>
    <ul v-if="quests.openQuests.length > 0" class="quest-list">
      <li v-for="quest in quests.openQuests" :key="quest.id" class="quest">
        <div class="quest__row">
          <button
            class="quest__head"
            :aria-expanded="expanded.has(quest.id)"
            @click="toggleExpanded(quest.id)"
          >
            <span class="quest__title">
              {{ quest.title }}
              <span v-if="dueLabel(quest)" class="faint">· {{ dueLabel(quest) }}</span>
            </span>
            <span class="num quest__xp">+{{ xpForSize[quest.size] }}</span>
          </button>
          <button
            class="icon-button"
            :aria-label="`Quest bearbeiten: ${quest.title}`"
            title="Quest bearbeiten"
            @click="editingQuest = quest"
          >
            <PencilIcon />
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
            <button class="button button--action" @click="complete(quest)">Abschließen</button>
            <button class="button button--ghost" @click="remove(quest)">Löschen</button>
          </div>
        </div>
      </li>
    </ul>
    <p v-else class="muted">Alle Quests erledigt. Neue anlegen oder einen gemütlichen Abend machen.</p>
  </section>

  <section v-if="quests.completedQuests.length > 0" class="section" aria-label="Erledigte Quests">
    <h2>Erledigt</h2>
    <ul class="quest-list quest-list--done">
      <li v-for="quest in quests.completedQuests" :key="quest.id" class="done-item">
        <span class="done-item__title">{{ quest.title }}</span>
        <button
          class="icon-button"
          :aria-label="`Quest bearbeiten: ${quest.title}`"
          title="Quest bearbeiten"
          @click="editingQuest = quest"
        >
          <PencilIcon />
        </button>
        <button class="button button--ghost done-item__reopen" @click="quests.reopenQuest(quest)">
          Wieder öffnen
        </button>
      </li>
    </ul>
  </section>
</template>

<style scoped>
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
  flex-wrap: wrap;
}

.size-chip {
  min-height: 44px;
}

.size-chip--active {
  border-color: var(--red);
  color: var(--red);
  font-weight: 600;
}

.date-input {
  min-width: 0;
}

.quest-list {
  display: flex;
  flex-direction: column;
}

.quest {
  border-bottom: 1px dotted var(--line);
  padding: var(--space-1) 0;
}

.quest:last-child {
  border-bottom: none;
}

.quest__head {
  width: 100%;
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--space-3);
  background: transparent;
  border: none;
  color: var(--ink);
  font-family: var(--font-body);
  font-size: var(--font-size-base);
  text-align: left;
  padding: var(--space-2) 0;
  min-height: 44px;
  cursor: pointer;
}

.quest__row {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}

.quest__row .quest__head {
  flex: 1;
  min-width: 0;
}

.quest__head:hover .quest__title {
  color: var(--red);
}

.quest__title {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  min-width: 0;
}

.quest__xp {
  color: var(--ink-2);
  white-space: nowrap;
  flex-shrink: 0;
}

.icon-button {
  display: grid;
  place-items: center;
  flex: 0 0 44px;
  width: 44px;
  height: 44px;
  padding: 0;
  border: 0;
  border-radius: var(--radius);
  background: transparent;
  color: var(--ink-2);
  cursor: pointer;
}

.icon-button:hover {
  background: rgba(19, 19, 17, 0.06);
  color: var(--red);
}

.icon-button:focus-visible {
  outline: 2px solid var(--red);
  outline-offset: 2px;
}

.quest__body {
  padding: 0 0 var(--space-3);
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
  flex-shrink: 0;
}

.step__done {
  color: var(--ink-3);
  text-decoration: line-through;
}

.step-add {
  display: flex;
  gap: var(--space-2);
}

.step-add input {
  flex: 1;
}

.quest__actions {
  display: flex;
  gap: var(--space-2);
}

.quest-list--done .done-item {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  color: var(--ink-3);
  padding: var(--space-1) 0;
  border-bottom: 1px dotted var(--line);
}

.done-item__title {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.done-item__reopen {
  white-space: nowrap;
}

.quest-list--done .done-item:last-child {
  border-bottom: none;
}
</style>
