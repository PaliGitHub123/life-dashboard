<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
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

onMounted(() => {
  void schedule.load()
  void quests.load()
  void habits.load()
  void profile.refresh()
})

const todayBlocks = computed(() => schedule.blocksForDate(today))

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

const showDone = ref(false)
</script>

<template>
  <h1>Heute</h1>

  <FocusCard />

  <section class="card">
    <h2 class="card-title">Termine heute</h2>
    <ul v-if="todayBlocks.length > 0" class="block-list">
      <li v-for="block in todayBlocks" :key="block.id" class="block">
        <label class="block__check">
          <input
            type="checkbox"
            :checked="block.done"
            :aria-label="`Erledigt: ${block.start} ${categoryLabel[block.category]}`"
            @change="schedule.toggleDone(block)"
          />
        </label>
        <span class="block__time muted">{{ block.start }}–{{ block.end }}</span>
        <span class="block__label">
          {{ categoryLabel[block.category] }}
          <span v-if="block.title" class="faint">· {{ block.title }}</span>
        </span>
        <span v-if="block.tentative" class="block__badge">Vorschlag</span>
      </li>
    </ul>
    <p v-else class="muted">Keine Termine heute.</p>
  </section>

  <section class="card">
    <h2 class="card-title">Nächste Quest</h2>
    <template v-if="quests.nextQuest">
      <p class="quest-next">
        <strong>{{ quests.nextQuest.title }}</strong>
        <span class="accent">+{{ xpForSize[quests.nextQuest.size] }} XP</span>
      </p>
      <p class="faint">
        {{ quests.stepsFor(quests.nextQuest.id).length }} Schritte
      </p>
      <RouterLink class="button" :to="{ name: 'quests' }">Quests öffnen</RouterLink>
    </template>
    <template v-else>
      <p class="muted">Keine offenen Quests.</p>
      <RouterLink class="button" :to="{ name: 'quests' }">Quest anlegen</RouterLink>
    </template>
  </section>

  <section class="card">
    <h2 class="card-title">Habits heute</h2>
    <ul v-if="habits.habitsToday.length > 0" class="habit-list">
      <li v-for="habit in habits.habitsToday" :key="habit.id" class="habit">
        <div class="habit__info">
          <span>{{ habit.name }}</span>
          <span class="faint habit__streak">
            {{ habits.streakFor(habit) }} Tage
            <template v-if="habit.type === 'weeklyTarget'"> · {{ habit.targetPerWeek }}/Woche</template>
          </span>
        </div>
        <div class="habit__actions">
          <button
            v-if="!habits.checkedToday(habit.id) && habits.jokersUsedThisWeek(habit.id) === 0"
            class="button button--ghost"
            aria-label="Joker für diese Woche nutzen"
            title="Joker (rettet diese Woche den Streak)"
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
            {{ habits.checkedToday(habit.id) ? '✓ Erledigt' : 'Abhaken' }}
          </button>
        </div>
      </li>
    </ul>
    <template v-else>
      <p class="muted">Noch keine Habits angelegt.</p>
      <RouterLink class="button" :to="{ name: 'profile' }">Habit anlegen</RouterLink>
    </template>
  </section>

  <section v-if="showDone" class="card">
    <h2 class="card-title">Streaks</h2>
    <ul class="streak-list">
      <li>Lernen: <strong>{{ profile.focusStreak }}</strong> Tage</li>
      <li>Erholung: <strong>{{ profile.recoveryStreak }}</strong> Tage</li>
      <li>Zeit zu zweit: <strong>{{ profile.coupleStreak }}</strong> Tage</li>
    </ul>
  </section>
  <button class="button button--ghost toggle-streaks" @click="showDone = !showDone">
    {{ showDone ? 'Streaks ausblenden' : 'Streaks anzeigen' }}
  </button>
</template>

<style scoped>
h1 {
  margin-bottom: var(--space-4);
}

.card {
  margin-bottom: var(--space-4);
}

.block-list,
.habit-list {
  display: flex;
  flex-direction: column;
}

.block,
.habit {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--color-border);
  min-height: 44px;
}

.block:last-child,
.habit:last-child {
  border-bottom: none;
}

.block__check input {
  width: 22px;
  height: 22px;
  accent-color: var(--color-accent);
}

.block__time {
  font-variant-numeric: tabular-nums;
  font-size: var(--font-size-sm);
  white-space: nowrap;
}

.block__label {
  flex: 1;
  min-width: 0;
}

.block__badge {
  font-size: 11px;
  color: var(--color-text-faint);
  border: 1px solid var(--color-border);
  border-radius: 999px;
  padding: 2px 8px;
  white-space: nowrap;
}

.quest-next {
  display: flex;
  justify-content: space-between;
  gap: var(--space-2);
  margin-bottom: var(--space-2);
}

.habit {
  justify-content: space-between;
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
  border-color: var(--color-accent);
  color: var(--color-accent);
  background: var(--color-accent-soft);
}

.streak-list li {
  padding: var(--space-1) 0;
}

.toggle-streaks {
  width: 100%;
}
</style>
