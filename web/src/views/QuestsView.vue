<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import type { Quest, QuestSize } from '@shared/types'
import { useQuestsStore } from '@/stores/quests'
import { useProfileStore } from '@/stores/profile'
import { dateKey } from '@/rules/dates'
import PencilIcon from '@/components/PencilIcon.vue'
import QuestEditModal from '@/components/QuestEditModal.vue'
import QuestSplitModal from '@/components/QuestSplitModal.vue'
import FeatureTour from '@/components/FeatureTour.vue'
import { QUESTS_TOUR_STEPS } from '@/config/tour'

const quests = useQuestsStore()
const profile = useProfileStore()

// --- guided tour ("?" button) ---
const tourOpen = ref(false)

onMounted(() => {
  void quests.load()
  void profile.refresh()
})

const title = ref('')
const size = ref<QuestSize>('medium')
const dueDate = ref('')
const categoryId = ref<string | null>(null)
const categoryName = ref('')
const categoryError = ref('')
const expanded = ref<Set<string>>(new Set())
const editingQuest = ref<Quest | null>(null)
const splittingQuest = ref<Quest | null>(null)
const draggedQuestId = ref<string | null>(null)
const draggedCategoryId = ref<string | null>(null)

const sizeLabels: Record<QuestSize, string> = { small: 'klein', medium: 'mittel', large: 'groß' }
const xpForSize: Record<QuestSize, number> = {
  small: profile.config.xp.questSmall,
  medium: profile.config.xp.questMedium,
  large: profile.config.xp.questLarge,
}

const categoryGroups = computed(() => [
  {
    id: null,
    name: 'Ohne Kategorie',
    quests: quests.quests
      .filter(
        (quest) =>
          !quest.categoryId || !quests.categories.some((category) => category.id === quest.categoryId),
      )
      .sort((a, b) => Number(a.completedAt !== null) - Number(b.completedAt !== null)),
  },
  ...quests.categories.map((category) => ({
    id: category.id,
    name: category.name,
    quests: quests.quests
      .filter((quest) => quest.categoryId === category.id)
      .sort((a, b) => Number(a.completedAt !== null) - Number(b.completedAt !== null)),
  })),
])

async function addQuest(): Promise<void> {
  const trimmed = title.value.trim()
  if (trimmed === '') return
  await quests.addQuest({
    title: trimmed,
    size: size.value,
    dueDate: dueDate.value === '' ? null : dueDate.value,
    categoryId: categoryId.value,
  })
  title.value = ''
  dueDate.value = ''
  categoryId.value = null
}

async function addCategory(): Promise<void> {
  categoryError.value = ''
  const added = await quests.addCategory(categoryName.value)
  if (!added) {
    categoryError.value = 'Bitte einen eindeutigen Namen mit höchstens 80 Zeichen eingeben.'
    return
  }
  categoryName.value = ''
}

function toggleExpanded(id: string): void {
  const next = new Set(expanded.value)
  if (next.has(id)) next.delete(id)
  else next.add(id)
  expanded.value = next
}

async function complete(quest: Quest): Promise<void> {
  await quests.completeQuest(quest)
  await profile.refresh()
}

async function remove(quest: Quest): Promise<void> {
  await quests.deleteQuest(quest)
}

async function saveQuest(input: {
  title: string
  size: QuestSize
  dueDate: string | null
  categoryId: string | null
}): Promise<void> {
  if (editingQuest.value === null) return
  await quests.updateQuest(editingQuest.value, input)
  editingQuest.value = null
}

function startDragging(quest: Quest, event: DragEvent): void {
  draggedQuestId.value = quest.id
  if (event.dataTransfer !== null && event.dataTransfer !== undefined) {
    event.dataTransfer.effectAllowed = 'move'
    event.dataTransfer.setData('text/plain', quest.id)
  }
}

async function dropOnCategory(categoryId: string | null, event: DragEvent): Promise<void> {
  const questId = event.dataTransfer?.getData('text/plain') || draggedQuestId.value
  draggedQuestId.value = null
  if (questId === null) return
  const quest = quests.quests.find((item) => item.id === questId)
  if (quest === undefined || (quest.categoryId ?? null) === categoryId) return
  await quests.moveQuest(quest, categoryId)
}

function startDraggingCategory(category: { id: string }, event: DragEvent): void {
  draggedCategoryId.value = category.id
  if (event.dataTransfer !== null && event.dataTransfer !== undefined) {
    event.dataTransfer.effectAllowed = 'move'
    event.dataTransfer.setData('text/plain', `category:${category.id}`)
  }
}

async function dropCategoryOn(target: { id: string }, event: DragEvent): Promise<void> {
  // Quests drag with their plain id; categories prefix themselves so a quest
  // dropped on a category chip is ignored here.
  const data = event.dataTransfer?.getData('text/plain') ?? ''
  const draggedId = data.startsWith('category:') ? data.slice('category:'.length) : draggedCategoryId.value
  draggedCategoryId.value = null
  if (draggedId === null || draggedId === '' || draggedId === target.id) return
  const toIndex = quests.categories.findIndex((category) => category.id === target.id)
  if (toIndex === -1) return
  await quests.moveCategory(draggedId, toIndex)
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
  <QuestSplitModal v-if="splittingQuest" :quest="splittingQuest" @close="splittingQuest = null" />
  <FeatureTour v-if="tourOpen" :steps="QUESTS_TOUR_STEPS" @close="tourOpen = false" />
  <div class="page-head">
    <h1>Quests</h1>
    <button
      class="page-help"
      aria-label="Hilfe: Rundgang starten"
      title="Rundgang starten"
      @click="tourOpen = true"
    >
      ?
    </button>
  </div>

  <section class="section" aria-label="Quest-Kategorien verwalten">
    <h2>Kategorien</h2>
    <form class="category-form" @submit.prevent="addCategory">
      <input
        v-model="categoryName"
        type="text"
        maxlength="80"
        placeholder="Neue Kategorie, z. B. Uni"
        aria-label="Neue Quest-Kategorie"
      />
      <button type="submit" class="button" :disabled="categoryName.trim() === ''">Hinzufügen</button>
    </form>
    <p v-if="categoryError !== ''" class="category-error">{{ categoryError }}</p>
    <p v-if="quests.categories.length > 0" class="category-list__hint">
      Kategorien ziehen, um die Reihenfolge zu ändern.
    </p>
    <ul v-if="quests.categories.length > 0" class="category-list">
      <li
        v-for="category in quests.categories"
        :key="category.id"
        class="category-list__item"
        :class="{
          'category-list__item--dragging': draggedCategoryId === category.id,
          'category-list__item--drag-over': draggedCategoryId !== null && draggedCategoryId !== category.id,
        }"
        draggable="true"
        @dragstart="startDraggingCategory(category, $event)"
        @dragend="draggedCategoryId = null"
        @dragover.prevent
        @drop.prevent="dropCategoryOn(category, $event)"
      >
        <span>{{ category.name }}</span>
        <button
          class="button button--ghost"
          :aria-label="`Kategorie löschen: ${category.name}`"
          title="Kategorie löschen; Quests bleiben erhalten"
          @click="quests.deleteCategory(category)"
        >
          ×
        </button>
      </li>
    </ul>
  </section>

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
        <select v-model="categoryId" aria-label="Quest-Kategorie">
          <option :value="null">Ohne Kategorie</option>
          <option v-for="category in quests.categories" :key="category.id" :value="category.id">
            {{ category.name }}
          </option>
        </select>
        <button type="submit" class="button button--primary">Anlegen</button>
      </div>
    </form>
  </section>

  <section class="section" aria-label="Quests nach Kategorie">
    <h2>
      Quests · {{ quests.openQuests.length }} offen · {{ quests.completedQuests.length }} erledigt
    </h2>
    <p class="category-board__hint">Quests zwischen Kategorien ziehen oder ihre Kategorie über den Stift ändern.</p>
    <div v-if="quests.quests.length > 0 || quests.categories.length > 0" class="category-board">
      <section
        v-for="group in categoryGroups"
        :key="group.id ?? 'uncategorized'"
        class="category-lane"
        :class="{ 'category-lane--drag-over': draggedQuestId !== null }"
        :aria-label="`Kategorie ${group.name}`"
        @dragover.prevent
        @drop.prevent="dropOnCategory(group.id, $event)"
      >
        <h3 class="category-lane__title">{{ group.name }} <span class="num">{{ group.quests.length }}</span></h3>
        <p v-if="group.quests.length === 0" class="category-lane__empty">Quest hierher ziehen</p>
        <ul v-else class="quest-list">
          <li
            v-for="quest in group.quests"
            :key="quest.id"
            class="quest"
            :class="{
              'quest--dragging': draggedQuestId === quest.id,
              'quest--done': quest.completedAt !== null,
            }"
            draggable="true"
            @dragstart="startDragging(quest, $event)"
            @dragend="draggedQuestId = null"
          >
            <div class="quest__row">
              <button
                class="quest__head"
                :aria-expanded="expanded.has(quest.id)"
                @click="toggleExpanded(quest.id)"
              >
                <span class="quest__title" :class="{ 'quest__title--full': expanded.has(quest.id) }">
                  {{ quest.title }}
                  <span v-if="dueLabel(quest)" class="faint">· {{ dueLabel(quest) }}</span>
                  <span v-if="quest.completedAt !== null" class="quest__done-label">· erledigt</span>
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
              <div class="quest__actions">
                <button
                  v-if="quest.completedAt === null"
                  class="button button--action"
                  @click="complete(quest)"
                >
                  Abschließen
                </button>
                <button v-else class="button" @click="quests.reopenQuest(quest)">Wieder öffnen</button>
                <button
                  v-if="quest.completedAt === null"
                  class="button"
                  :aria-label="`Kleiner machen: ${quest.title}`"
                  title="Aufgabe in einen winzigen ersten Schritt teilen"
                  @click="splittingQuest = quest"
                >
                  Kleiner machen
                </button>
                <button class="button button--ghost" @click="remove(quest)">Löschen</button>
              </div>
            </div>
          </li>
        </ul>
      </section>
    </div>
    <p v-else class="muted">Alle Quests erledigt. Neue anlegen oder einen gemütlichen Abend machen.</p>
  </section>
</template>

<style scoped>
.add-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

.category-form {
  display: flex;
  gap: var(--space-2);
}

.category-form input {
  flex: 1;
  min-width: 0;
}

.category-error {
  margin-top: var(--space-2);
  color: var(--red);
  font-size: var(--font-size-sm);
}

.category-list {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
  margin-top: var(--space-3);
}

.category-list__hint {
  margin-top: var(--space-2);
  color: var(--ink-3);
  font-size: var(--font-size-sm);
}

.category-list__item {
  display: flex;
  align-items: center;
  gap: var(--space-1);
  min-height: 44px;
  padding-left: var(--space-3);
  border: 1px solid var(--line);
  border-radius: var(--radius);
  cursor: grab;
  transition: background 0.15s ease;
}

.category-list__item--dragging {
  opacity: 0.4;
}

.category-list__item--drag-over {
  border-style: dashed;
  border-color: var(--ink-3);
}

.category-board {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-3);
  margin-top: var(--space-3);
}

.category-board__hint {
  margin-top: var(--space-2);
  color: var(--ink-2);
  font-size: var(--font-size-sm);
}

.category-lane {
  min-width: 0;
  min-height: 96px;
  padding: var(--space-3);
  border: 1px dotted var(--line);
  border-radius: var(--radius);
  transition: background 0.15s ease;
}

.category-lane--drag-over {
  background: rgba(215, 25, 33, 0.035);
}

.category-lane__title {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--space-2);
  padding-bottom: var(--space-2);
  border-bottom: 1px dotted var(--line);
}

.category-lane__title .num {
  color: var(--ink-3);
  font-size: var(--font-size-sm);
}

.category-lane__empty {
  padding: var(--space-3) 0;
  color: var(--ink-3);
  font-size: var(--font-size-sm);
  text-align: center;
}

.quest--dragging {
  opacity: 0.4;
}

.quest--done .quest__title,
.quest--done .quest__xp {
  color: var(--ink-3);
}

.quest__done-label {
  color: var(--ink-3);
  font-size: var(--font-size-sm);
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
  align-items: center;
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
  flex: 1;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  min-width: 0;
}

/* When expanded the full title wraps instead of being cut off. */
.quest__title--full {
  white-space: normal;
  overflow-wrap: anywhere;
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

.quest__actions {
  display: flex;
  gap: var(--space-2);
}

@media (min-width: 768px) {
  .category-board {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    align-items: start;
  }
}
</style>
