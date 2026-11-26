<script setup lang="ts">
import { ChevronLeft, ChevronRight } from '@lucide/vue'
import { dateKey, formatDate, plusDays, weekDays } from '~/utils/planner'
import type { PlannerItem } from '~/composables/useWorkspace'

const props = defineProps<{ day: Date, items: PlannerItem[] }>()
const emit = defineEmits<{ select: [Date] }>()
const shown = ref(new Date(props.day.getFullYear(), props.day.getMonth(), 1))
watch(
  () => props.day,
  (day) => {
    shown.value = new Date(day.getFullYear(), day.getMonth(), 1)
  }
)
const dates = computed(() => {
  const first = weekDays(shown.value)[0]!
  const last = new Date(shown.value.getFullYear(), shown.value.getMonth() + 1, 0)
  const count = Math.ceil((((shown.value.getDay() + 6) % 7) + last.getDate()) / 7) * 7
  return Array.from({ length: count }, (_, index) => plusDays(first, index))
})
const occupied = computed(
  () => new Set(props.items.filter(i => i.data.start).map(i => dateKey(i.data.start!)))
)
const today = dateKey(new Date())
function move(n: number) {
  shown.value = new Date(shown.value.getFullYear(), shown.value.getMonth() + n, 1)
}
</script>

<template>
  <div class="month-card">
    <div class="month-heading">
      <h3>{{ formatDate(shown, { month: 'long', year: 'numeric' }) }}</h3>
      <button
        class="icon-button small"
        aria-label="Mois précédent"
        @click="move(-1)"
      >
        <ChevronLeft :size="17" />
      </button><button
        class="icon-button small"
        aria-label="Mois suivant"
        @click="move(1)"
      >
        <ChevronRight :size="17" />
      </button>
    </div>
    <div class="month-grid">
      <span
        v-for="(d, i) in ['L', 'M', 'M', 'J', 'V', 'S', 'D']"
        :key="i"
      >{{ d }}</span>
      <button
        v-for="d in dates"
        :key="dateKey(d)"
        :aria-label="formatDate(d, { dateStyle: 'full' })"
        :aria-pressed="dateKey(d) === dateKey(day)"
        :class="{
          outside: d.getMonth() !== shown.getMonth(),
          current: dateKey(d) === today,
          selected: dateKey(d) === dateKey(day),
          occupied: occupied.has(dateKey(d)),
        }"
        @click="emit('select', d)"
      >
        {{ d.getDate() }}
      </button>
    </div>
  </div>
</template>

<style scoped lang="scss">
.month-card {
  padding: 15px;
}

.month-heading {
  gap: 1px;
  margin-bottom: 8px;
}

.month-grid {
  display: grid;
  grid-template-columns: repeat(7, minmax(0, 1fr));
  place-items: center center;
  gap: 2px 0;

  > span {
    font-size: 0.69rem;
    font-weight: 600;
    color: var(--muted);
    padding: 5px;
  }

  button {
    position: relative;
    display: grid;
    place-items: center;
    width: min(100%, 32px);
    aspect-ratio: 1;
    font-size: 0.81rem;
    border-radius: 50%;
    font-variant-numeric: tabular-nums;
  }

  button.outside {
    color: var(--muted);
  }

  button:hover {
    background: var(--foam);
  }

  button.current {
    box-shadow: inset 0 0 0 1px var(--roast);
  }

  button.selected {
    color: var(--page);
    background: var(--espresso);
  }

  .occupied::after {
    position: absolute;
    bottom: 1px;
    content: '';
    width: 3px;
    height: 3px;
    border-radius: 50%;
    background: currentcolor;
  }
}

@media (width <= 1180px) {
  .month-card {
    padding: 13px;
  }
}

@media (width <= 465px) {
  .month-card {
    display: none;
  }
}
</style>
