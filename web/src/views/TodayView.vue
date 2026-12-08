<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import type { Quest, QuestSize, ScheduleBlock } from '@shared/types'
import { useScheduleStore } from '@/stores/schedule'
import { useQuestsStore } from '@/stores/quests'
import { useHabitsStore } from '@/stores/habits'
import { useProfileStore } from '@/stores/profile'
import { useCompassStore } from '@/stores/compass'
import { useWeeklyGoalsStore } from '@/stores/weeklyGoals'
import { addDays, dateKey, weekStart } from '@/rules/dates'
import { goalForecast, type ForecastItem } from '@/rules/goalForecast'
import { countScheduleCompletions } from '@/rules/scheduleProgress'
import { welcomeBack, questsDueUntil } from '@/rules/compassWelcome'
import FocusCard from '@/components/FocusCard.vue'
import PencilIcon from '@/components/PencilIcon.vue'
import CheckIcon from '@/components/CheckIcon.vue'
import QuestEditModal from '@/components/QuestEditModal.vue'
import QuestSplitModal from '@/components/QuestSplitModal.vue'
import FeatureTour from '@/components/FeatureTour.vue'
import { TODAY_TOUR_STEPS } from '@/config/tour'

const schedule = useScheduleStore()
const quests = useQuestsStore()
const habits = useHabitsStore()
const profile = useProfileStore()
const compass = useCompassStore()
const goalsStore = useWeeklyGoalsStore()

const today = dateKey(new Date())
const todayLong = new Date().toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long' })

onMounted(() => {
  void schedule.load()
  void quests.load()
  void habits.load()
  void profile.refresh()
  void compass.load()
  void goalsStore.load()
})

// --- welcome back ("Willkommen zurück", Kompass) ---

const dismissedWelcome = ref(false)
const welcomeRestarted = ref(false)
const welcomeNoFunTasks = ref(false)

const welcome = computed(() => welcomeBack(profile.events, today))
const welcomeVisible = computed(
  () => welcome.value.showWelcome && !dismissedWelcome.value && !welcomeRestarted.value,
)

/** Open quests due today or earlier — the backlog "Alle auf später verschieben" clears. */
const dueQuests = computed(() => questsDueUntil(quests.quests, today))

async function startWelcomeRestart(): Promise<void> {
  const task = await compass.restart()
  if (task === null) {
    welcomeNoFunTasks.value = true
  } else {
    welcomeRestarted.value = true
  }
}

/**
 * "Alle auf später verschieben": removes the due dates of all open quests
 * due today or earlier. No XP deduction, no penalty — postponing is free.
 */
async function postponeAllQuests(): Promise<void> {
  const list = dueQuests.value
  for (const quest of list) {
    await quests.updateQuest(quest, {
      title: quest.title,
      size: quest.size,
      dueDate: null,
      categoryId: quest.categoryId ?? null,
    })
  }
}

const todayBlocks = computed(() => schedule.blocksForDate(today))

// --- weekly goal forecast ---

const monday = computed(() => weekStart(today))

const forecast = computed(() => {
  const first = monday.value
  const last = addDays(first, 6)
  const weekEvents = profile.events.filter((event) => {
    const day = dateKey(event.at)
    return day >= first && day <= last
  })
  const counts: Record<string, number> = {
    focusRounds: weekEvents.filter(
      (event) => event.type === 'focus_session_completed' && (event.kind === 'round15' || event.kind === 'round25'),
    ).length,
    recoveryBlocks: countScheduleCompletions(profile.events, 'recovery', first, last),
    coupleBlocks: countScheduleCompletions(profile.events, 'couple', first, last),
    questsCompleted: weekEvents.filter((event) => event.type === 'quest_completed').length,
  }
  return goalForecast(
    today,
    goalsStore.goals.map((goal) => ({
      title: goal.title,
      counter: goal.counter,
      target: goal.target,
      done: counts[goal.counter] ?? 0,
    })),
  )
})

function forecastLine(item: ForecastItem): string {
  if (item.daysLeft === 1) {
    return `Noch ${item.remaining} von ${item.target} ${item.title}, alle heute.`
  }
  return `Noch ${item.remaining} von ${item.target} ${item.title}, ${item.perDay} pro Tag bis Sonntag.`
}

// --- habits: 3 visible, the rest behind a toggle; checked ones slide down ---

const MAX_VISIBLE_HABITS = 3

const habitsExpanded = ref(false)

/**
 * Unchecked habits first (creation order), checked ones slide to the
 * bottom. Collapsed only the first 3 are visible; the toggle reveals the
 * rest.
 */
const orderedHabits = computed(() => [
  ...habits.habitsToday.filter((habit) => !habits.checkedToday(habit.id)),
  ...habits.habitsToday.filter((habit) => habits.checkedToday(habit.id)),
])

const visibleHabits = computed(() =>
  habitsExpanded.value ? orderedHabits.value : orderedHabits.value.slice(0, MAX_VISIBLE_HABITS),
)

const hiddenHabitCount = computed(() => Math.max(0, orderedHabits.value.length - MAX_VISIBLE_HABITS))

const categoryLabel: Record<string, string> = {
  uni: 'Uni',
  job: 'Job',
  study: 'Lernen',
  recovery: 'Erholung',
  couple: 'Zeit zu zweit',
}

const visibleQuests = computed(() => quests.openQuests.slice(0, 3))

const xpForSize: Record<string, number> = {
  small: profile.config.xp.questSmall,
  medium: profile.config.xp.questMedium,
  large: profile.config.xp.questLarge,
}

// --- guided tour ("?" button) ---
const tourOpen = ref(false)
const editingQuest = ref<Quest | null>(null)
const splittingQuest = ref<Quest | null>(null)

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

async function toggleBlockDone(block: ScheduleBlock): Promise<void> {
  await schedule.toggleDone(block)
  await profile.refresh()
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
  <FeatureTour v-if="tourOpen" :steps="TODAY_TOUR_STEPS" @close="tourOpen = false" />
  <div class="page-head">
    <h1>{{ todayLong }}</h1>
    <button
      class="page-help"
      aria-label="Hilfe: Rundgang starten"
      title="Rundgang starten"
      @click="tourOpen = true"
    >
      ?
    </button>
  </div>

  <section v-if="welcomeVisible" class="section" aria-label="Willkommen zurück">
    <p class="welcome__text">Willkommen zurück. Du kannst direkt wieder einsteigen — klein ist genug.</p>
    <div class="welcome__actions">
      <button class="button button--primary" @click="startWelcomeRestart">Kleiner Neustart</button>
      <button v-if="dueQuests.length > 0" class="button" @click="postponeAllQuests">
        Alle auf später verschieben
      </button>
      <button
        class="icon-button"
        aria-label="Hinweis schließen"
        title="Hinweis schließen"
        @click="dismissedWelcome = true"
      >
        ×
      </button>
    </div>
    <p v-if="welcomeNoFunTasks" class="muted welcome__empty">
      Du hast noch keine Spaßaufgaben. Leg eine im Kompass an.
    </p>
  </section>

  <section class="section" aria-label="Termine heute">
    <h2>Termine</h2>
    <ul v-if="todayBlocks.length > 0" class="block-list">
      <li v-for="block in todayBlocks" :key="block.id" class="row" :class="{ 'row--done': block.done }">
        <label
          v-if="block.category === 'recovery' || block.category === 'couple'"
          class="row__check"
        >
          <input
            type="checkbox"
            :checked="block.done"
            :aria-label="`Erledigt: ${block.start} ${categoryLabel[block.category]}`"
            @change="toggleBlockDone(block)"
          />
        </label>
        <span class="row__time num">{{ block.start }}</span>
        <span class="chip" :data-cat="block.category" :style="block.color ? { '--dot': block.color } : undefined">{{ categoryLabel[block.category] }}</span>
        <span v-if="block.title" class="row__title">{{ block.title }}</span>
        <span v-if="block.tentative" class="row__badge">Vorschlag</span>
      </li>
    </ul>
    <p v-else class="muted">Keine Termine heute — der Tag gehört dir.</p>
  </section>

  <section class="section" aria-label="Wochenziel-Prognose">
    <h2>Wochenziele heute</h2>
    <p v-if="goalsStore.goals.length === 0" class="muted">
      Keine Wochenziele angelegt. In der Woche kannst du welche festlegen.
    </p>
    <ul v-else-if="forecast.items.length > 0" class="forecast-list">
      <li v-for="item in forecast.items" :key="item.title">{{ forecastLine(item) }}</li>
    </ul>
    <p v-else class="muted">Alle Wochenziele für diese Woche sind geschafft.</p>
  </section>

  <section class="section" aria-label="Quests">
    <div class="section-head">
      <h2>
        <RouterLink class="section-title" :to="{ name: 'quests' }">Quests</RouterLink>
      </h2>
      <RouterLink
        class="button section-head__add"
        :to="{ name: 'quests' }"
        aria-label="Quest anlegen"
        title="Quest anlegen"
        >+</RouterLink
      >
    </div>
    <ul v-if="visibleQuests.length > 0" class="quest-list">
      <li v-for="(quest, index) in visibleQuests" :key="quest.id" class="quest-next">
        <span class="quest-next__title">{{ quest.title }}</span>
        <span class="num quest-next__xp">+{{ xpForSize[quest.size] }}</span>
        <button
          v-if="index === 0"
          class="button quest-next__split"
          :aria-label="`Kleiner machen: ${quest.title}`"
          title="Aufgabe in einen winzigen ersten Schritt teilen"
          @click="splittingQuest = quest"
        >
          Kleiner machen
        </button>
        <button
          class="icon-button"
          :aria-label="`Quest bearbeiten: ${quest.title}`"
          title="Quest bearbeiten"
          @click="editingQuest = quest"
        >
          <PencilIcon />
        </button>
      </li>
    </ul>
    <template v-else>
      <p class="muted">Keine offenen Quests.</p>
      <RouterLink class="button" :to="{ name: 'quests' }">Quest anlegen</RouterLink>
    </template>
  </section>

  <section class="section" aria-label="Habits heute">
    <div class="section-head">
      <h2>Habits</h2>
      <RouterLink
        class="button section-head__add"
        :to="{ name: 'profile', hash: '#habits' }"
        aria-label="Habit anlegen"
        title="Habit anlegen"
        >+</RouterLink
      >
    </div>
    <ul v-if="visibleHabits.length > 0" class="habit-list">
      <li v-for="habit in visibleHabits" :key="habit.id" class="habit">
        <div class="habit__info">
          <span>{{ habit.name }}</span>
          <span class="faint habit__streak num">
            <template v-if="habits.streakFor(habit) > 0">{{ habits.streakFor(habit) }} Tage</template>
            <template v-else>noch kein Streak</template>
          </span>
        </div>
        <div class="habit__actions">
          <button
            v-if="!habits.checkedToday(habit.id) && habits.jokersUsedThisWeek(habit.id) === 0"
            class="button button--ghost"
            aria-label="Joker für diese Woche nutzen"
            title="Joker — rettet diese Woche den Streak"
            @click="habits.useJoker(habit)"
          >
            Joker
          </button>
          <button
            class="habit__check"
            :class="{ 'habit__check--done': habits.checkedToday(habit.id) }"
            :aria-label="`Habit abhaken: ${habit.name}`"
            :aria-pressed="habits.checkedToday(habit.id)"
            :title="habits.checkedToday(habit.id) ? 'Erledigt' : 'Abhaken'"
            @click="habits.checkHabit(habit)"
          >
            <CheckIcon />
          </button>
        </div>
      </li>
    </ul>
    <button
      v-if="hiddenHabitCount > 0"
      class="button button--ghost habit-toggle"
      :aria-expanded="habitsExpanded"
      @click="habitsExpanded = !habitsExpanded"
    >
      {{
        habitsExpanded
          ? '↑'
          : `↓ (+${hiddenHabitCount})`
      }}
    </button>
    <template v-if="visibleHabits.length === 0">
      <p v-if="habits.habits.length === 0" class="muted">Noch keine Habits angelegt.</p>
      <p v-else class="muted">Heute sind keine Habits fällig.</p>
      <RouterLink v-if="habits.habits.length === 0" class="button" :to="{ name: 'profile', hash: '#habits' }">Habit anlegen</RouterLink>
    </template>
  </section>

  <section class="section" aria-label="Fokus">
    <h2>Fokus</h2>
    <FocusCard />
  </section>
</template>

<style scoped>
.section-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  margin-bottom: var(--space-3);
}

.section-head h2 {
  margin-bottom: 0;
}

.section-head__add {
  min-height: 36px;
  min-width: 36px;
  padding: 0;
  font-size: 18px;
  line-height: 1;
}

/* ---------- shared row ---------- */

.block-list {
  display: flex;
  flex-direction: column;
}

/* ---------- weekly goal forecast ---------- */

.forecast-list {
  display: flex;
  flex-direction: column;
}

.forecast-list li {
  display: flex;
  align-items: center;
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.forecast-list li:last-child {
  border-bottom: none;
}

.row {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.block-list .row:last-child {
  border-bottom: none;
}

.row--done .row__title,
.row--done .row__time {
  color: var(--ink-3);
  text-decoration: line-through;
}

.row__check input {
  width: 20px;
  height: 20px;
}

.row__time {
  width: 48px;
  flex-shrink: 0;
  font-weight: 600;
  font-size: 14px;
}

.row__title {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.row__badge {
  font-size: 11px;
  color: var(--ink-2);
  border: 1px dotted var(--ink-3);
  border-radius: var(--radius);
  padding: 2px 8px;
  white-space: nowrap;
}

/* ---------- welcome back ---------- */

.welcome__text {
  margin: 0 0 var(--space-3);
}

.welcome__actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2);
}

.welcome__empty {
  margin: var(--space-3) 0 0;
}

/* ---------- quests ---------- */

.section-title {
  color: inherit;
  text-decoration: none;
}

.section-title:hover {
  color: var(--red);
}

.quest-list {
  display: flex;
  flex-direction: column;
}

.quest-next {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.quest-list .quest-next:last-child {
  border-bottom: none;
}

.quest-next__title {
  font-family: var(--font-display);
  font-size: var(--font-size-lg);
  font-weight: 600;
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.quest-next__xp {
  color: var(--red);
  font-weight: 600;
  white-space: nowrap;
}

.quest-next__split {
  flex: none;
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

/* ---------- habits ---------- */

.habit-list {
  display: flex;
  flex-direction: column;
}

.habit {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.habit:last-child {
  border-bottom: none;
}

.habit-toggle {
  margin-top: var(--space-2);
  min-height: 44px;
}

.habit__info {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.habit__streak {
  font-size: var(--font-size-sm);
}

.habit__actions {
  display: flex;
  gap: var(--space-2);
  flex-shrink: 0;
}

.habit__check {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 44px;
  height: 44px;
  padding: 0;
  background: transparent;
  border: 1px solid var(--line);
  border-radius: var(--radius);
  color: var(--ink-3);
  cursor: pointer;
  transition:
    background 0.15s ease,
    color 0.15s ease,
    border-color 0.15s ease;
}

.habit__check:hover {
  border-color: var(--ink-2);
  color: var(--ink);
}

.habit__check--done {
  border-color: var(--yellow);
  background: var(--yellow);
  color: var(--ink);
}
</style>
