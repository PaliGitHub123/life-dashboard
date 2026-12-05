<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import type { Habit, Reward } from '@shared/types'
import { useProfileStore } from '@/stores/profile'
import { useFocusStore } from '@/stores/focus'
import { useHabitsStore } from '@/stores/habits'
import { useQuestsStore } from '@/stores/quests'
import { useScheduleStore } from '@/stores/schedule'
import { useCompassStore } from '@/stores/compass'
import { db } from '@/db/database'
import { createEntity, newId, softDelete, appendEvent } from '@/db/repo'
import { exportData, importData, SchemaMismatchError } from '@/services/backup'
import { getSetting, setSetting } from '@/db/seed'
import { MAX_FOCUS_REMINDERS } from '@/rules/focusReminders'
import { SCHEMA_VERSION } from '@shared/types'
import FeatureTour from '@/components/FeatureTour.vue'
import PencilIcon from '@/components/PencilIcon.vue'
import HabitEditModal from '@/components/HabitEditModal.vue'
import { PROFILE_TOUR_STEPS } from '@/config/tour'
import { useWeeklyGoalsStore } from '@/stores/weeklyGoals'

const profile = useProfileStore()
const focus = useFocusStore()
const habits = useHabitsStore()
const weeklyGoalsStore = useWeeklyGoalsStore()
const questsStore = useQuestsStore()
const scheduleStore = useScheduleStore()
const compassStore = useCompassStore()

// --- guided tour ("?" button) ---
const tourOpen = ref(false)

onMounted(() => {
  void profile.refresh()
  void weeklyGoalsStore.load()
  void habits.load()
  void loadRewards()
  void loadCompassHint()
})

// --- Kompass ---
const compassHintVisible = ref(false)

async function loadCompassHint(): Promise<void> {
  compassHintVisible.value = (await getSetting('compassHintSeen')) !== true
}

async function dismissCompassHint(): Promise<void> {
  compassHintVisible.value = false
  await setSetting('compassHintSeen', true)
}

// --- Level ---
const levelProgress = computed(() => {
  const info = profile.level
  return info.xpForNextLevel === 0
    ? 0
    : Math.min(100, Math.round((info.xpIntoLevel / info.xpForNextLevel) * 100))
})

// --- Rewards ---
const rewards = ref<Reward[]>([])
const rewardName = ref('')
const rewardCost = ref(10)
const rewardError = ref('')

async function loadRewards(): Promise<void> {
  rewards.value = (await db.rewards.toArray()).filter((reward) => reward.deletedAt === null)
}

async function addReward(): Promise<void> {
  const name = rewardName.value.trim()
  if (name === '' || rewardCost.value < 1) return
  await createEntity(db.rewards, { name, cost: rewardCost.value, redeemedAt: null })
  rewardName.value = ''
  rewardCost.value = 10
  await loadRewards()
}

async function redeemReward(reward: Reward): Promise<void> {
  if (profile.coins < reward.cost) {
    rewardError.value = `Noch ${reward.cost - profile.coins} Münzen nötig.`
    return
  }
  rewardError.value = ''
  const now = new Date().toISOString()
  await db.rewards.update(reward.id, { redeemedAt: now, updatedAt: now })
  await appendEvent({ id: newId(), at: now, type: 'reward_redeemed', rewardId: reward.id, cost: reward.cost })
  await profile.refresh()
  await loadRewards()
}

async function deleteReward(reward: Reward): Promise<void> {
  await softDelete(db.rewards, reward.id)
  await loadRewards()
}

// --- Habits ---
const habitName = ref('')
const habitType = ref<Habit['type']>('weekdays')
const habitWeekdays = ref<number[]>([1, 3, 5])
const habitTarget = ref(4)
const newReminder = ref('')

const editingHabit = ref<Habit | null>(null)

async function saveHabit(input: {
  name: string
  type: Habit['type']
  weekdays: number[]
  targetPerWeek: number
}): Promise<void> {
  if (editingHabit.value === null) return
  await habits.updateHabit(editingHabit.value, input)
  editingHabit.value = null
}

// Display order Monday first; stored value is 0=Sunday..6=Saturday.
const weekdayChoices = [
  { label: 'Mo', value: 1 },
  { label: 'Di', value: 2 },
  { label: 'Mi', value: 3 },
  { label: 'Do', value: 4 },
  { label: 'Fr', value: 5 },
  { label: 'Sa', value: 6 },
  { label: 'So', value: 0 },
]

function toggleWeekday(day: number): void {
  const next = new Set(habitWeekdays.value)
  if (next.has(day)) next.delete(day)
  else next.add(day)
  habitWeekdays.value = [...next]
}

const ALL_WEEKDAYS = [1, 2, 3, 4, 5, 6, 0]

function toggleAllWeekdays(): void {
  habitWeekdays.value = habitWeekdays.value.length === 7 ? [] : [...ALL_WEEKDAYS]
}

async function addHabit(): Promise<void> {
  const name = habitName.value.trim()
  if (name === '') return
  await habits.addHabit({
    name,
    type: habitType.value,
    weekdays: habitType.value === 'weekdays' ? habitWeekdays.value : [],
    targetPerWeek: habitType.value === 'weeklyTarget' ? habitTarget.value : 0,
  })
  habitName.value = ''
}

async function deleteHabit(habit: Habit): Promise<void> {
  await habits.deleteHabit(habit)
}

async function updateReminder(index: number, event: Event): Promise<void> {
  const target = event.target
  if (!(target instanceof HTMLInputElement)) return
  const reminders = [...focus.reminders]
  reminders[index] = target.value
  await focus.saveReminders(reminders)
}

async function addReminder(): Promise<void> {
  const reminder = newReminder.value.trim()
  if (reminder === '' || focus.reminders.length >= MAX_FOCUS_REMINDERS) return
  await focus.saveReminders([...focus.reminders, reminder])
  newReminder.value = ''
}

async function deleteReminder(index: number): Promise<void> {
  await focus.saveReminders(focus.reminders.filter((_, reminderIndex) => reminderIndex !== index))
}

// --- Backup ---
const backupMessage = ref('')

async function downloadBackup(): Promise<void> {
  const data = await exportData()
  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const anchor = document.createElement('a')
  anchor.href = url
  anchor.download = `life-dashboard-backup-${new Date().toISOString().slice(0, 10)}.json`
  anchor.click()
  URL.revokeObjectURL(url)
  backupMessage.value = 'Backup exportiert.'
}

const importInput = ref<HTMLInputElement | null>(null)

async function onImportFile(event: Event): Promise<void> {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (file === undefined) return
  if (!window.confirm('Import ersetzt alle aktuellen Daten. Weiter?')) {
    input.value = ''
    return
  }
  try {
    const parsed: unknown = JSON.parse(await file.text())
    const result = await importData(parsed as Parameters<typeof importData>[0])
    await profile.refresh()
    await habits.load()
    await questsStore.load()
    await scheduleStore.load()
    await compassStore.load()
    await weeklyGoalsStore.load()
    await focus.refreshReminders()
    await loadRewards()
    backupMessage.value = `Import OK: ${result.counts.events} Ereignisse, ${result.counts.quests} Quests.`
  } catch (error) {
    if (error instanceof SchemaMismatchError) {
      backupMessage.value = `Falsche Schema-Version: ${error.found} (erwartet ${SCHEMA_VERSION}).`
    } else {
      backupMessage.value = 'Import fehlgeschlagen: ungültige Datei.'
    }
  }
  input.value = ''
}
</script>

<template>
  <HabitEditModal
    v-if="editingHabit"
    :habit="editingHabit"
    @save="saveHabit"
    @close="editingHabit = null"
  />
  <FeatureTour v-if="tourOpen" :steps="PROFILE_TOUR_STEPS" @close="tourOpen = false" />
  <div class="page-head">
    <h1>Profil</h1>
    <button
      class="page-help"
      aria-label="Hilfe: Rundgang starten"
      title="Rundgang starten"
      @click="tourOpen = true"
    >
      ?
    </button>
  </div>

  <section class="section" aria-label="Kompass">
    <div v-if="compassHintVisible" class="compass-hint">
      <p>Schreib dein Warum auf, solange du motiviert bist.</p>
      <button class="button button--ghost" @click="dismissCompassHint">Verstanden</button>
    </div>
    <RouterLink class="button compass-lost-button" to="/compass/lost">Ich habe den Faden verloren</RouterLink>
    <RouterLink class="compass-entry" to="/compass">
      <span>Kompass</span>
      <span class="faint compass-entry__detail">Mein Warum, Zwischenziele, kleiner Neustart</span>
    </RouterLink>
  </section>

  <section class="section" aria-label="Level und Münzen">
    <div class="level-line">
      <span class="level-badge">Level {{ profile.level.level }}</span>
      <span class="num level-xp muted">{{ profile.xp }} XP</span>
      <span class="num coins">{{ profile.coins }} Münzen</span>
    </div>
    <div class="level-bar" role="progressbar" :aria-valuenow="levelProgress">
      <div class="level-bar__fill" :style="{ width: `${levelProgress}%` }" />
    </div>
    <p class="faint level-next">
      {{ profile.level.xpIntoLevel }}/{{ profile.level.xpForNextLevel }} XP bis Level
      {{ profile.level.level + 1 }}
    </p>
    <p class="faint">
      Wochenziele: {{ weeklyGoalsStore.goals.map((goal) => goal.title).join(' · ') }}
    </p>
  </section>

  <section class="section" aria-label="Belohnungen">
    <h2>Belohnungen</h2>
    <ul v-if="rewards.length > 0" class="reward-list">
      <li v-for="reward in rewards" :key="reward.id" class="reward" :class="{ 'reward--done': reward.redeemedAt !== null }">
        <span class="reward__name">
          {{ reward.name }}
          <span v-if="reward.redeemedAt !== null" class="faint">· eingelöst</span>
        </span>
        <span class="num reward__cost muted">{{ reward.cost }}</span>
        <button
          v-if="reward.redeemedAt === null"
          class="button reward__button"
          :disabled="profile.coins < reward.cost"
          @click="redeemReward(reward)"
        >
          Einlösen
        </button>
        <button class="button button--ghost" :aria-label="`Belohnung löschen: ${reward.name}`" @click="deleteReward(reward)">
          ×
        </button>
      </li>
    </ul>
    <p v-else class="muted">Noch keine Belohnungen.</p>
    <p v-if="rewardError !== ''" class="reward-error">{{ rewardError }}</p>
    <form class="reward-form" @submit.prevent="addReward">
      <input v-model="rewardName" type="text" placeholder="z. B. Kinoabend, Lieblingsessen" aria-label="Belohnung" />
      <input v-model.number="rewardCost" type="number" min="1" class="reward-form__cost num" aria-label="Kosten in Münzen" />
      <button type="submit" class="button">Hinzufügen</button>
    </form>
  </section>

  <section id="habits" class="section" aria-label="Habits verwalten">
    <h2>Habits</h2>
    <ul class="habit-list">
      <li v-for="habit in habits.habits" :key="habit.id" class="habit">
        <span class="habit__name">
          {{ habit.name }}
          <span class="faint habit__detail">
            {{ habit.type === 'weekdays' ? habit.weekdays.map(habits.weekdayLabel).join(' ') : `${habit.targetPerWeek} von 7` }}
            · {{ habits.streakFor(habit) }} Tage
          </span>
        </span>
        <button
          class="icon-button"
          :aria-label="`Habit bearbeiten: ${habit.name}`"
          title="Habit bearbeiten"
          @click="editingHabit = habit"
        >
          <PencilIcon />
        </button>
        <button class="button button--ghost" :aria-label="`Habit löschen: ${habit.name}`" @click="deleteHabit(habit)">
          ×
        </button>
      </li>
    </ul>
    <form class="habit-form" @submit.prevent="addHabit">
      <input v-model="habitName" type="text" placeholder="Neues Habit, z. B. Bewegung" aria-label="Habit-Name" />
      <div class="habit-form__row">
        <label class="habit-form__radio">
          <input v-model="habitType" type="radio" value="weekdays" name="habit-type" />
          <span>Feste Tage</span>
        </label>
        <label class="habit-form__radio">
          <input v-model="habitType" type="radio" value="weeklyTarget" name="habit-type" />
          <span>Wochenziel</span>
        </label>
      </div>
      <div v-if="habitType === 'weekdays'" class="habit-form__row weekday-row">
        <button
          type="button"
          class="button weekday-chip"
          :class="{ 'weekday-chip--active': habitWeekdays.length === 7 }"
          aria-label="Alle Wochentage auswählen"
          @click="toggleAllWeekdays"
        >
          {{ habitWeekdays.length === 7 ? 'Keine' : 'Alle' }}
        </button>
        <button
          v-for="day in weekdayChoices"
          :key="day.value"
          type="button"
          class="button weekday-chip"
          :class="{ 'weekday-chip--active': habitWeekdays.includes(day.value) }"
          :aria-pressed="habitWeekdays.includes(day.value)"
          @click="toggleWeekday(day.value)"
        >
          {{ day.label }}
        </button>
      </div>
      <div v-else class="habit-form__row">
        <label class="muted habit-form__target-label">
          Ziel pro Woche:
          <input v-model.number="habitTarget" type="number" min="1" max="7" class="habit-form__target num" />
        </label>
      </div>
      <button type="submit" class="button button--primary">Habit anlegen</button>
    </form>
  </section>

  <section class="section" aria-label="Fokus-Erinnerungen bearbeiten">
    <h2>Fokus-Routine</h2>
    <p class="faint reminder-hint">Diese Checkboxen erscheinen vor jeder Fokusrunde.</p>
    <ul class="reminder-list">
      <li v-for="(reminder, index) in focus.reminders" :key="index" class="reminder">
        <input
          :value="reminder"
          type="text"
          maxlength="80"
          :aria-label="`Fokus-Erinnerung ${index + 1}`"
          @change="updateReminder(index, $event)"
        />
        <button
          class="button button--ghost"
          :aria-label="`Fokus-Erinnerung löschen: ${reminder}`"
          @click="deleteReminder(index)"
        >
          ×
        </button>
      </li>
    </ul>
    <form v-if="focus.reminders.length < MAX_FOCUS_REMINDERS" class="reminder-form" @submit.prevent="addReminder">
      <input
        v-model="newReminder"
        type="text"
        maxlength="80"
        placeholder="Neue Erinnerung"
        aria-label="Neue Fokus-Erinnerung"
      />
      <button type="submit" class="button" :disabled="newReminder.trim() === ''">Hinzufügen</button>
    </form>
    <p class="faint reminder-hint">{{ focus.reminders.length }}/{{ MAX_FOCUS_REMINDERS }} Erinnerungen</p>
  </section>

  <section class="section" aria-label="Backup">
    <h2>Backup</h2>
    <p class="faint backup-hint">
      Export sichert alle Daten inklusive Ereignis-Log (Schema-Version 3). Import ersetzt die
      aktuellen Daten.
    </p>
    <div class="backup-actions">
      <button class="button" @click="downloadBackup">Export</button>
      <button class="button" @click="importInput?.click()">Import</button>
      <input ref="importInput" type="file" accept="application/json" class="visually-hidden" @change="onImportFile" />
    </div>
    <p v-if="backupMessage !== ''" class="backup-message muted">{{ backupMessage }}</p>
  </section>
</template>

<style scoped>
.compass-hint {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  margin-bottom: var(--space-3);
}

.compass-lost-button {
  align-self: flex-start;
  color: var(--ink-2);
  margin-bottom: var(--space-3);
}

.compass-entry {
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 2px;
  min-height: 44px;
  text-decoration: none;
}

.compass-entry__detail {
  font-size: var(--font-size-sm);
}

.level-line {
  display: flex;
  align-items: baseline;
  gap: var(--space-3);
  flex-wrap: wrap;
  margin-bottom: var(--space-3);
}

.level-badge {
  font-family: var(--font-display);
  background: var(--ink);
  color: var(--bg);
  border-radius: var(--radius);
  padding: 2px 12px;
  font-weight: 600;
}

.level-xp {
  font-weight: 600;
}

.coins {
  margin-left: auto;
  color: var(--red);
  font-weight: 600;
}

.level-bar {
  height: 8px;
  background: var(--bg-raised);
  border: 1px solid var(--line);
  border-radius: 999px;
  overflow: hidden;
}

.level-bar__fill {
  height: 100%;
  background: var(--yellow);
  transition: width 0.3s ease;
}

.level-next {
  margin: var(--space-2) 0 var(--space-1);
  font-size: var(--font-size-sm);
}

.reward-list,
.habit-list,
.reminder-list {
  display: flex;
  flex-direction: column;
  margin-bottom: var(--space-3);
}

.reward,
.habit,
.reminder {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: var(--space-2) 0;
  border-bottom: 1px dotted var(--line);
  min-height: 44px;
}

.reward:last-child,
.habit:last-child,
.reminder:last-child {
  border-bottom: none;
}

.reward--done .reward__name {
  color: var(--ink-3);
}

.reward__name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.reward__cost {
  white-space: nowrap;
}

.reward__button {
  min-height: 40px;
}

.reward-error {
  color: var(--red);
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-2);
}

.reward-form,
.habit-form,
.reminder-form {
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}

.reward-form {
  flex-direction: row;
  flex-wrap: wrap;
}

.reward-form input:first-child {
  flex: 1;
  min-width: 160px;
}

.reward-form__cost {
  width: 90px;
}

.habit__name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.habit__detail {
  font-size: var(--font-size-sm);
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

.habit-form__row {
  display: flex;
  gap: var(--space-2);
  flex-wrap: wrap;
  align-items: center;
}

.habit-form__radio {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  color: var(--ink-2);
  min-height: 44px;
}

.habit-form__radio input {
  width: 18px;
  height: 18px;
}

.weekday-row {
  display: grid;
  grid-template-columns: repeat(8, minmax(0, 1fr));
  flex-wrap: nowrap;
}

.weekday-row .button {
  min-height: 40px;
  padding: 0 2px;
  font-size: 13px;
  white-space: nowrap;
}

.weekday-chip--active {
  border-color: var(--red);
  color: var(--red);
  font-weight: 600;
}

.habit-form__target-label {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}

.habit-form__target {
  width: 80px;
}

.reminder-hint {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-2);
}

.reminder input {
  flex: 1;
  min-width: 0;
}

.reminder-form {
  flex-direction: row;
  flex-wrap: wrap;
}

.reminder-form input {
  flex: 1;
  min-width: 160px;
}

.backup-hint {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-3);
}

.backup-actions {
  display: flex;
  gap: var(--space-2);
}

.visually-hidden {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip: rect(0 0 0 0);
}

.backup-message {
  margin-top: var(--space-2);
  font-size: var(--font-size-sm);
}
</style>
