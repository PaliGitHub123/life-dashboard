const router = createRouter({
  history: createWebHashHistory(),
  routes,
})

const routes = [
  {
    path: '/',
    name: 'today',
    component: () => import('@/views/TodayView.vue'),
  },
  {
    path: '/quests',
    name: 'quests',
    component: () => import('@/views/QuestsView.vue'),
  },
  {
    path: '/week',
    name: 'week',
    component: () => import('@/views/WeekView.vue'),
  },
  {
    path: '/profile',
    name: 'profile',
    component: () => import('@/views/ProfileView.vue'),
  },
]

export default createRouter({
  history: createWebHashHistory(),
  routes,
  scrollBehavior(to) {
    if (to.hash !== '') {
      return { el: to.hash, behavior: 'smooth' }
    }
    return { top: 0 }
  },
})
