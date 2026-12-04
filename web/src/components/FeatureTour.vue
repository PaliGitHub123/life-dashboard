<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import type { TourStep } from '@/config/tour'

/**
 * Guided tour: a dimmed overlay with a spotlight on the current step's
 * element and a popup explaining it. "Weiter" advances, the last step
 * closes the tour. A missing target element falls back to a centered
 * popup without a highlight.
 */

const props = defineProps<{ steps: TourStep[] }>()
const emit = defineEmits<{ close: [] }>()

const index = ref(0)
const targetRect = ref<{ top: number; left: number; width: number; height: number } | null>(null)

const step = computed(() => props.steps[index.value] ?? props.steps[0])
const isLast = computed(() => index.value === props.steps.length - 1)

function updateRect(): void {
  const selector = step.value.selector
  if (selector === undefined) {
    targetRect.value = null
    return
  }
  const element = document.querySelector(selector)
  if (element === null) {
    targetRect.value = null
    return
  }
  const rect = element.getBoundingClientRect()
  targetRect.value = { top: rect.top, left: rect.left, width: rect.width, height: rect.height }
}

async function applyStep(): Promise<void> {
  await nextTick()
  const selector = step.value.selector
  if (selector !== undefined) {
    document.querySelector(selector)?.scrollIntoView({ block: 'center', behavior: 'smooth' })
  }
  updateRect()
}

function onReposition(): void {
  updateRect()
}

onMounted(async () => {
  window.addEventListener('resize', onReposition)
  window.addEventListener('scroll', onReposition, true)
  await applyStep()
})

onBeforeUnmount(() => {
  window.removeEventListener('resize', onReposition)
  window.removeEventListener('scroll', onReposition, true)
})

async function next(): Promise<void> {
  if (isLast.value) {
    emit('close')
    return
  }
  index.value++
  await applyStep()
}

function skip(): void {
  emit('close')
}

const popupStyle = computed(() => {
  const rect = targetRect.value
  const width = Math.min(340, window.innerWidth - 16)
  if (rect === null) {
    return {
      width: `${width}px`,
      left: '50%',
      top: '50%',
      transform: 'translate(-50%, -50%)',
    }
  }
  const left = Math.max(8, Math.min(rect.left, window.innerWidth - width - 8))
  const below = rect.top + rect.height + 8
  const popupHeight = 190
  // Prefer below the target; if it would overflow the viewport, place above.
  const useBelow = below + popupHeight < window.innerHeight
  const top = useBelow ? below : Math.max(8, rect.top - popupHeight - 8)
  return { width: `${width}px`, left: `${left}px`, top: `${top}px` }
})
</script>

<template>
  <div class="tour" role="dialog" aria-label="Rundgang">
    <div
      v-if="targetRect !== null"
      class="tour__spotlight"
      :style="{
        top: `${targetRect.top - 6}px`,
        left: `${targetRect.left - 6}px`,
        width: `${targetRect.width + 12}px`,
        height: `${targetRect.height + 12}px`,
      }"
    />
    <div class="tour__popup" :style="popupStyle">
      <p class="faint tour__counter">{{ index + 1 }}/{{ steps.length }}</p>
      <h2 class="tour__title">{{ step.title }}</h2>
      <p class="tour__text">{{ step.text }}</p>
      <div class="tour__actions">
        <button class="button button--ghost" @click="skip">Überspringen</button>
        <button class="button button--primary tour__next" @click="next">
          {{ isLast ? 'Fertig' : 'Weiter' }}
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.tour__spotlight {
  position: fixed;
  z-index: 1000;
  border: 1px solid var(--accent, #4ade80);
  border-radius: var(--radius);
  box-shadow: 0 0 0 200vmax rgba(14, 15, 17, 0.6);
  pointer-events: none;
  transition: all 0.2s ease;
}

.tour__popup {
  position: fixed;
  z-index: 1001;
  background: var(--bg-raised, #1a1c1f);
  border: 1px solid var(--line);
  border-radius: var(--radius);
  padding: var(--space-3);
  box-shadow: 0 4px 24px rgba(0, 0, 0, 0.4);
}

.tour__counter {
  margin: 0 0 var(--space-1);
  font-size: var(--font-size-sm);
}

.tour__title {
  margin: 0 0 var(--space-2);
  font-size: 1rem;
}

.tour__text {
  margin: 0 0 var(--space-3);
  color: var(--ink-2);
  font-size: var(--font-size-sm);
  line-height: 1.5;
}

.tour__actions {
  display: flex;
  justify-content: space-between;
  gap: var(--space-2);
}

.tour__actions .button {
  min-height: 44px;
}

.tour__next {
  min-width: 96px;
}
</style>
