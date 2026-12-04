import { createRouter, createWebHashHistory } from 'vue-router'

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
  {
    path: '/compass',
    name: 'compass',
    component: () => import('@/views/CompassView.vue'),
  },
  {
    path: '/compass/lost',
    name: 'compass-lost',
    component: () => import('@/views/CompassLostView.vue'),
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
