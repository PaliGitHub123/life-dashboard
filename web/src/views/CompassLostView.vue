<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import type { FocusSession } from '@shared/types'
import { db } from '@/db/database'
import { notDeleted } from '@/db/repo'
import { dateKey, parseDateKey } from '@/rules/dates'
import { compassStats, type CompassHabit } from '@/rules/compassStats'
import { useCompassStore, whyQuestion, type CompassField } from '@/stores/compass'
import FeatureTour from '@/components/FeatureTour.vue'
import { COMPASS_LOST_TOUR_STEPS } from '@/config/tour'

/**
 * "Ich habe den Faden verloren": strictly read-only. It shows the saved
 * "Warum", what has been achieved so far, the next milestone and the
 * "Kleiner Neustart" button. No inputs here.
 */

const router = useRouter()
const compass = useCompassStore()

// --- guided tour ("?" button) ---
const tourOpen = ref(false)

const stats = ref({ focusMinutes: 0, questsCompleted: 0, longestStreak: 0, daysSinceFirstEntry: 0 })
const restartHint = ref('')

onMounted(async () => {
  await compass.load()
  const [events, focusSessions, habits] = await Promise.all([
    db.events.toArray(),
    db.focusSessions.toArray(),
    db.habits.toArray(),
  ])
  stats.value = compassStats(
    events,
    focusSessions as Pick<FocusSession, 'id' | 'minutes'>[],
    habits.filter(notDeleted) as unknown as CompassHabit[],
    dateKey(new Date()),
  )
})

const why = computed(() => compass.entry)

// The questions shown are the saved custom questions (see CompassView);
// fields without one use the default question.
const WHY_FIELDS: CompassField[] = ['whyStudy', 'wantToReach', 'whatExcited']

const fields = computed(() =>
  WHY_FIELDS.map((field) => ({
    field,
    label: whyQuestion(field, why.value),
    text: why.value?.[field] ?? '',
  })),
)

const hasAnyWhy = computed(() => fields.value.some((field) => field.text.trim() !== ''))

function formatFocusTime(minutes: number): string {
  // Session minutes are fractional (seconds / 60); display whole minutes.
  const total = Math.round(minutes)
  if (total < 60) return `${total} Minuten`
  const hours = Math.floor(total / 60)
  const rest = total % 60
  return rest === 0 ? `${hours} Stunden` : `${hours}:${String(rest).padStart(2, '0')} Stunden`
}

const nextMilestone = computed(() => compass.nextMilestone)

const daysUntilNextMilestone = computed(() => {
  if (nextMilestone.value === null) return 0
  const today = parseDateKey(dateKey(new Date())).getTime()
  const target = parseDateKey(nextMilestone.value.date).getTime()
  return Math.round((target - today) / 86_400_000)
})

async function restart(): Promise<void> {
  restartHint.value = ''
  const task = await compass.restart()
  if (task === null) {
    restartHint.value = 'Noch keine Spaßaufgaben. Lege eine im Kompass an.'
    return
  }
  await router.push({ name: 'today' })
}
</script>

<template>
  <FeatureTour v-if="tourOpen" :steps="COMPASS_LOST_TOUR_STEPS" @close="tourOpen = false" />
  <div class="page-head">
    <h1>Ich habe den Faden verloren</h1>
    <button
      class="page-help"
      aria-label="Hilfe: Rundgang starten"
      title="Rundgang starten"
      @click="tourOpen = true"
    >
      ?
    </button>
  </div>

  <section class="section" aria-label="Mein Warum">
    <h2>Mein Warum</h2>
    <template v-if="hasAnyWhy">
      <div v-for="field in fields" :key="field.field" class="why">
        <p class="faint why__label">{{ field.label }}</p>
        <p v-if="field.text.trim() !== ''" class="why__text">{{ field.text }}</p>
      </div>
    </template>
    <p v-else class="muted">
      Du hast dein Warum noch nicht aufgeschrieben. Das ist genau der Moment dafür, sobald du
      wieder Schwung fühlst.
    </p>
    <RouterLink class="button lost-link" to="/compass">Im Kompass ansehen und ändern</RouterLink>
  </section>

  <section class="section" aria-label="Das habe ich schon geschafft">
    <h2>Das habe ich schon geschafft</h2>
    <ul v-if="stats.focusMinutes > 0 || stats.questsCompleted > 0 || stats.longestStreak > 0" class="stats">
      <li>{{ formatFocusTime(stats.focusMinutes) }} Fokuszeit</li>
      <li>{{ stats.questsCompleted }} erledigte Quests</li>
      <li>Längste Serie: {{ stats.longestStreak }} Tage</li>
    </ul>
    <p v-else class="muted">Es geht los, sobald du die erste Runde machst.</p>
  </section>

  <section class="section" aria-label="Nächstes Zwischenziel">
    <h2>Nächstes Zwischenziel</h2>
    <p v-if="nextMilestone !== null" class="milestone">
      <span class="milestone__title">{{ nextMilestone.title }}</span>
      <span class="muted">
        {{ new Date(nextMilestone.date).toLocaleDateString('de-DE') }} ·
        {{ daysUntilNextMilestone }}
        {{ daysUntilNextMilestone === 1 ? 'Tag' : 'Tage' }} bis dahin
      </span>
    </p>
    <p v-else class="muted">Noch kein Zwischenziel angelegt.</p>
  </section>

  <section class="section" aria-label="Kleiner Neustart">
    <button class="button button--primary restart" @click="restart">Kleiner Neustart</button>
    <p v-if="restartHint !== ''" class="muted restart-hint">
      {{ restartHint }}
      <RouterLink to="/compass">Zum Kompass</RouterLink>
    </p>
    <p v-else class="faint restart-hint">15 Minuten mit einer Spaßaufgabe, ohne Pflicht.</p>
  </section>

  <p class="faint counseling">
    Hält die fehlende Motivation über Wochen an, oder fühlt sich vieles leer an, kann die
    psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos.
  </p>
</template>

<style scoped>
.why {
  margin-bottom: var(--space-3);
}

.why__label {
  font-size: var(--font-size-sm);
  margin-bottom: var(--space-1);
}

.why__text {
  white-space: pre-wrap;
}

.lost-link {
  margin-top: var(--space-2);
}

.stats {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}

.stats li {
  min-height: 32px;
  display: flex;
  align-items: center;
  border-bottom: 1px dotted var(--line);
}

.stats li:last-child {
  border-bottom: none;
}

.milestone {
  display: flex;
  flex-direction: column;
  gap: var(--space-1);
}

.milestone__title {
  font-weight: 600;
}

.restart {
  min-height: 48px;
  width: 100%;
}

.restart-hint {
  font-size: var(--font-size-sm);
  margin-top: var(--space-2);
}

.counseling {
  font-size: var(--font-size-sm);
  margin-top: var(--space-4);
}
</style>
