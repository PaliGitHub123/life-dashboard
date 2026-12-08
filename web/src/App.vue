<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useProfileStore } from '@/stores/profile'
import { useFocusStore } from '@/stores/focus'
import { useSplitPromptsStore } from '@/stores/splitPrompts'
import { seedIfEmpty } from '@/db/seed'
import { dateKey } from '@/rules/dates'
import FocusBar from '@/components/FocusBar.vue'
import FocusBreakModal from '@/components/FocusBreakModal.vue'
import FocusStartModal from '@/components/FocusStartModal.vue'
import AppSpinner from '@/components/AppSpinner.vue'

const profile = useProfileStore()
const focus = useFocusStore()
const splitPromptsStore = useSplitPromptsStore()

const ready = ref(false)
const showSpinner = ref(false)

onMounted(async () => {
  // The spinner only appears when loading takes longer than a beat.
  const timer = window.setTimeout(() => {
    showSpinner.value = true
  }, 400)
  try {
    await seedIfEmpty(dateKey(new Date()))
    await profile.refresh()
    await focus.load()
    await splitPromptsStore.load()
  } finally {
    window.clearTimeout(timer)
    ready.value = true
  }
})

const navItems = [
  { name: 'today', label: 'Heute' },
  { name: 'quests', label: 'To-dos' },
  { name: 'week', label: 'Woche' },
  { name: 'profile', label: 'Profil' },
]
</script>

<template>
  <div v-if="!ready" class="app-loading">
    <AppSpinner v-if="showSpinner" />
  </div>

  <template v-else>
    <FocusBar v-if="focus.session !== null || focus.breakEndsAt !== null" />
    <FocusBreakModal v-if="focus.roundComplete || focus.breakEnded" />
    <FocusStartModal v-if="focus.startPromptOpen" />

    <div class="app-shell">
      <nav class="sidebar">
        <div class="sidebar__title">Life Dashboard</div>
        <RouterLink
          v-for="item in navItems"
          :key="item.name"
          :to="{ name: item.name }"
          class="sidebar__item"
        >
          {{ item.label }}
        </RouterLink>
      </nav>

      <main
        class="app-main"
        :class="{ 'app-main--focus': focus.session !== null || focus.breakEndsAt !== null }"
      >
        <RouterView />
      </main>

      <nav class="bottom-nav">
        <RouterLink
          v-for="item in navItems"
          :key="item.name"
          :to="{ name: item.name }"
          class="bottom-nav__item"
        >
          {{ item.label }}
        </RouterLink>
      </nav>
    </div>
  </template>
</template>

<style scoped>
.app-loading {
  min-height: 100dvh;
  display: grid;
  place-items: center;
}
</style>
