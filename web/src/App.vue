<script setup lang="ts">
import { onMounted } from 'vue'
import { useProfileStore } from '@/stores/profile'
import { useFocusStore } from '@/stores/focus'
import { seedIfEmpty } from '@/db/seed'
import { dateKey } from '@/rules/dates'
import FocusBar from '@/components/FocusBar.vue'

const profile = useProfileStore()
const focus = useFocusStore()

onMounted(async () => {
  await seedIfEmpty(dateKey(new Date()))
  await profile.refresh()
  await focus.load()
})

const navItems = [
  { name: 'today', label: 'Heute' },
  { name: 'quests', label: 'Quests' },
  { name: 'week', label: 'Woche' },
  { name: 'profile', label: 'Profil' },
]
</script>

<template>
  <FocusBar v-if="focus.session !== null" />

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

    <main class="app-main" :class="{ 'app-main--focus': focus.session !== null }">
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
