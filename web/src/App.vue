<script setup lang="ts">
import { onMounted } from 'vue'
import { useProfileStore } from '@/stores/profile'
import { seedIfEmpty } from '@/db/seed'
import { dateKey } from '@/rules/dates'

const profile = useProfileStore()

onMounted(async () => {
  await seedIfEmpty(dateKey(new Date()))
  await profile.refresh()
})

const navItems = [
  { name: 'today', label: 'Heute', icon: '☀' },
  { name: 'quests', label: 'Quests', icon: '✓' },
  { name: 'week', label: 'Woche', icon: '▦' },
  { name: 'profile', label: 'Profil', icon: '●' },
]
</script>

<template>
  <div class="app-shell">
    <nav class="sidebar">
      <div class="sidebar__title">Life Dashboard</div>
      <RouterLink
        v-for="item in navItems"
        :key="item.name"
        :to="{ name: item.name }"
        class="sidebar__item"
      >
        <span class="bottom-nav__icon">{{ item.icon }}</span>
        <span>{{ item.label }}</span>
      </RouterLink>
    </nav>

    <main class="app-main">
      <RouterView />
    </main>

    <nav class="bottom-nav">
      <RouterLink
        v-for="item in navItems"
        :key="item.name"
        :to="{ name: item.name }"
        class="bottom-nav__item"
      >
        <span class="bottom-nav__icon">{{ item.icon }}</span>
        <span>{{ item.label }}</span>
      </RouterLink>
    </nav>
  </div>
</template>
