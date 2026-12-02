<script setup lang="ts">
import { computed, onMounted } from 'vue'
import { useScheduleStore } from '@/stores/schedule'
import { useQuestsStore } from '@/stores/quests'
import { useHabitsStore } from '@/stores/habits'
import { useProfileStore } from '@/stores/profile'
import { dateKey } from '@/rules/dates'
import FocusCard from '@/components/FocusCard.vue'

const schedule = useScheduleStore()
const quests = useQuestsStore()
const habits = useHabitsStore()
const profile = useProfileStore()

const today = dateKey(new Date())
const todayLong = new Date().toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long' })

onMounted(() => {
  void schedule.load()
  void quests.load()
  void habits.load()
  void profile.refresh()
})

const todayBlocks = computed(() => schedule.blocksForDate(today))

// --- habits: at most 5 visible, unchecked first ---

const MAX_VISIBLE_HABITS = 5

/** Time of today's latest check for a habit, 0 if unchecked today. */
function checkedAt(habitId: string): number {
  const stamps = habits
    .checksFor(habitId)
    .filter((event) => dateKey(event.at) === today)
    .map((event) => event.at)
    .sort()
  return stamps.length > 0 ? new Date(stamps[stamps.length - 1]).getTime() : 0
}

/**
 * Unchecked habits always stay visible and fill the slots first. Checked
 * habits only keep a slot while there is room; when there is none, the
 * earliest-checked ones drop out (FIFO) and habits further down move up.
 */
const visibleHabits = computed(() => {
  const all = habits.habitsToday
  if (all.length <= MAX_VISIBLE_HABITS) return all
  const unchecked = all.filter((habit) => !habits.checkedToday(habit.id))
  const checked = all
    .filter((habit) => habits.checkedToday(habit.id))
    .sort((a, b) => checkedAt(b.id) - checkedAt(a.id))
  return [...unchecked, ...checked].slice(0, MAX_VISIBLE_HABITS)
})

const hiddenHabitCount = computed(() => Math.max(0, habits.habitsToday.length - visibleHabits.value.length))

const categoryLabel: Record<string, string> = {
  uni: 'Uni',
  job: 'Job',
  study: 'Lernen',
  recovery: 'Erholung',
  couple: 'Zeit zu zweit',
}

const xpForSize: Record<string, number> = {
  small: profile.config.xp.questSmall,
  medium: profile.config.xp.questMedium,
  large: profile.config.xp.questLarge,
}

const nextQuest = computed(() => quests.nextQuest)
const openCount = computed(() => quests.openQuests.length)

const questSteps = computed(() => (nextQuest.value ? quests.stepsFor(nextQuest.value.id) : []))
const nextOpenStep = computed(() => questSteps.value.find((step) => !step.done))
</script>

<template>
  <h1>{{ todayLong }}</h1>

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
            @change="schedule.toggleDone(block)"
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

  <section class="section" aria-label="Quests">
    <div class="section-head">
      <h2>Quests</h2>
      <RouterLink
        class="button section-head__add"
        :to="{ name: 'quests' }"
        aria-label="Quest anlegen"
        title="Quest anlegen"
        >+</RouterLink
      >
    </div>
    <template v-if="nextQuest">
      <p class="quest-next">
        <span class="quest-next__title">{{ nextQuest.title }}</span>
        <span class="num quest-next__xp">+{{ xpForSize[nextQuest.size] }}</span>
      </p>
      <p v-if="nextOpenStep" class="muted quest-next__step">
        Nächster Schritt: {{ nextOpenStep.title }}
      </p>
      <div class="quest-next__row">
        <RouterLink class="button button--primary" :to="{ name: 'quests' }">
          {{ openCount > 1 ? `${openCount} offene Quests` : 'Quest öffnen' }}
        </RouterLink>
      </div>
    </template>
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
    <ul v-if="habits.habitsToday.length > 0" class="habit-list">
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
            class="button habit__check"
            :class="{ 'habit__check--done': habits.checkedToday(habit.id) }"
            :aria-label="`Habit abhaken: ${habit.name}`"
            @click="habits.checkHabit(habit)"
          >
            {{ habits.checkedToday(habit.id) ? 'Erledigt' : 'Abhaken' }}
          </button>
        </div>
      </li>
    </ul>
    <p v-if="hiddenHabitCount > 0" class="faint habit-overflow">
      +{{ hiddenHabitCount }} weitere heute — erledigte rutschen raus
    </p>
    <template v-else>
      <p class="muted">Noch keine Habits angelegt.</p>
      <RouterLink class="button" :to="{ name: 'profile' }">Habit anlegen</RouterLink>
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

/* ---------- quests ---------- */

.quest-next {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--space-3);
}

.quest-next__title {
  font-family: var(--font-display);
  font-size: var(--font-size-lg);
  font-weight: 600;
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

.quest-next__step {
  margin: var(--space-1) 0 var(--space-3);
  font-size: var(--font-size-sm);
}

.quest-next__row {
  margin-top: var(--space-3);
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

.habit-overflow {
  padding-top: var(--space-2);
  font-size: var(--font-size-sm);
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

.habit__check--done {
  border-color: var(--yellow);
  color: var(--ink);
  background: var(--yellow);
  font-weight: 600;
}
</style>
