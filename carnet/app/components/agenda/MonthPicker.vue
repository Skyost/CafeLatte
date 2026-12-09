<script setup lang="ts">
import { ChevronLeft, ChevronRight } from '@lucide/vue'
import { dateKey, formatDate, plusDays, weekDays } from '~/utils/planner'
import { agendaHolidayLabel, type AgendaHoliday } from '@cafe-latte/web/notebook'
import type { PlannerItem } from '~/composables/useWorkspace'

const props = defineProps<{ day: Date, items: PlannerItem[], holidayFor: (day: Date) => AgendaHoliday }>()
const emit = defineEmits<{ select: [Date] }>()
const shown = ref(new Date(props.day.getFullYear(), props.day.getMonth(), 1))
/** Show the month containing the agenda selection after a date change or a return to today. */
function showSelectedMonth() {
  shown.value = new Date(props.day.getFullYear(), props.day.getMonth(), 1)
}
watch(() => dateKey(props.day), showSelectedMonth)
defineExpose({ showSelectedMonth })
const dates = computed(() => {
  const first = weekDays(shown.value)[0]!
  const last = new Date(shown.value.getFullYear(), shown.value.getMonth() + 1, 0)
  const count = Math.ceil((((shown.value.getDay() + 6) % 7) + last.getDate()) / 7) * 7
  return Array.from({ length: count }, (_, index) => plusDays(first, index))
})
const cells = computed(() => dates.value.map((d) => {
  const holiday = props.holidayFor(d)
  const label = [formatDate(d, { dateStyle: 'full' }), agendaHolidayLabel(holiday)].filter(Boolean).join(' — ')
  return { d, ...holiday, label }
}))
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
      <Button
        variant="text"
        size="small"
        aria-label="Mois précédent"
        @click="move(-1)"
      >
        <template #icon>
          <ChevronLeft :size="17" />
        </template>
      </Button><Button
        variant="text"
        size="small"
        aria-label="Mois suivant"
        @click="move(1)"
      >
        <template #icon>
          <ChevronRight :size="17" />
        </template>
      </Button>
    </div>
    <div class="month-grid">
      <span
        v-for="(d, i) in ['L', 'M', 'M', 'J', 'V', 'S', 'D']"
        :key="i"
      >{{ d }}</span>
      <button
        v-for="{ d, vacation, publicHoliday, label } in cells"
        :key="dateKey(d)"
        :aria-label="label"
        :title="label"
        :aria-pressed="dateKey(d) === dateKey(day)"
        :class="{
          vacation,
          festive: publicHoliday,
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
    <div
      v-if="cells.some(c => c.vacation || c.publicHoliday)"
      class="month-legend"
    >
      <span
        v-if="cells.some(c => c.vacation)"
        class="vacation"
      >Vacances</span>
      <span
        v-if="cells.some(c => c.publicHoliday)"
        class="festive"
      >Jour férié</span>
    </div>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.month-card {
  padding: var(--space-4);
}

.month-heading {
  gap: 1px;
  margin-bottom: var(--space-2);
}

.month-legend {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-1) var(--space-3);
  margin-top: var(--space-3);
  font-size: var(--text-xs);
  color: var(--muted);

  span {
    display: inline-flex;
    align-items: center;
    gap: var(--space-1);
  }

  span::before {
    content: '';
    width: .75rem;
    height: .75rem;
    border-radius: 50%;
  }
}

.month-legend .vacation::before {
  background: var(--vacation-surface);
  border-bottom: 2px solid var(--vacation-mark);
}

.month-legend .festive::before, .month-grid button.festive {
  background: var(--accent-tint);
  border: 1px dashed var(--roast);
}

.month-grid {
  display: grid;
  grid-template-columns: repeat(7, minmax(0, 1fr));
  place-items: center center;
  gap: 2px 0;

  > span {
    font-size: var(--text-xs);
    font-weight: var(--weight-semibold);
    color: var(--muted);
    padding: var(--space-1);
  }

  button {
    position: relative;
    display: grid;
    place-items: center;
    width: min(100%, 32px);
    aspect-ratio: 1;
    font-size: var(--text-sm);
    border-radius: 50%;
    font-variant-numeric: tabular-nums;
  }

  button.vacation {
    background: var(--vacation-surface);

    &::before {
      content: '';
      position: absolute;
      inset-inline: 29%;
      bottom: 16%;
      height: 2px;
      border-radius: 2px;
      background: var(--vacation-mark);
    }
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

  button.selected, button.selected:hover {
    color: var(--page);
    background: var(--espresso);
  }

  button.selected.vacation::before {
    background: currentcolor;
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

@media (width <= #{$xl}) {
  .month-card {
    padding: var(--space-3);
  }
}

@media (width <= #{$sm}) {
  .month-card {
    display: none;
  }
}
</style>
