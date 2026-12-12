<script setup lang="ts">
import { agendaHolidayLabel, type AgendaHoliday } from '@cafe-latte/web/notebook'

const props = defineProps<{
  /** Visible dates, already ordered and filtered by the parent view. */
  dates: Date[]
  /** Date whose button is marked as selected. */
  selected: Date
  /** Reference day to highlight independently of the current selection. */
  today?: Date
  /** Optional lookup supplying separate vacation and public-holiday names. */
  holidayFor?: (date: Date) => AgendaHoliday
  /** Whether this day should carry the occupied-day marker. */
  occupied: (date: Date) => boolean
}>()
defineEmits<{ select: [Date] }>()
const weekday = new Intl.DateTimeFormat('fr-FR', { weekday: 'long' })
const month = new Intl.DateTimeFormat('fr-FR', { month: 'long', year: 'numeric' })
const short = new Intl.DateTimeFormat('fr-FR', { weekday: 'short' })
const days = computed(() => props.dates.map((date) => {
  const holiday = props.holidayFor?.(date) ?? {}
  const note = agendaHolidayLabel(holiday)
  return { date, ...holiday, label: [month.format(date), note].filter(Boolean).join(' — '), note }
}))
</script>

<template>
  <div
    class="week-strip"
    role="group"
    aria-label="Choisir un jour"
  >
    <button
      v-for="{ date, vacation, publicHoliday, label, note } in days"
      :key="date.getTime()"
      type="button"
      :title="note || undefined"
      :aria-pressed="date.toDateString() === selected.toDateString()"
      :class="{ vacation, festive: publicHoliday, selected: date.toDateString() === selected.toDateString(), current: date.toDateString() === today?.toDateString() }"
      @click="$emit('select', date)"
    >
      <span class="weekday">{{ weekday.format(date) }}</span>
      <abbr :title="weekday.format(date)">{{ short.format(date).replace('.', '') }}</abbr>
      <strong>{{ date.getDate() }}</strong>
      <span class="sr-only">{{ label }}</span>
      <i :class="{ occupied: occupied(date) }" />
    </button>
  </div>
</template>

<style scoped lang="scss">
.week-strip {
  container-type: inline-size;
  display: grid;
  grid-template-columns: repeat(7, minmax(0, 1fr));
  gap: var(--space-1);
  margin-bottom: var(--space-5);

  button {
    border: 1px solid var(--line);
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: var(--space-1);
    border-radius: var(--radius-md);
    padding: var(--space-2) 2px var(--space-2);
    background: var(--page);
    position: relative;
  }

  button.vacation {
    background: var(--vacation-surface);
    border-bottom: 2px solid var(--vacation-mark);
  }

  button.festive {
    border: 1px dashed var(--roast);

    &:not(.vacation, .selected) {
      background: var(--accent-tint);
    }
  }

  button:hover {
    border-color: var(--roast);
  }

  button .weekday, button abbr {
    text-transform: capitalize;
    font-size: var(--text-sm);
    color: var(--roast);
  }

  abbr {
    text-decoration: none;
  }

  .weekday {
    display: none;
  }

  @container (width >= 40rem) {
    abbr {
      display: none;
    }

    .weekday {
      display: inline;
    }
  }

  button strong {
    font-family: var(--serif);
    font-size: var(--text-xl);
    font-weight: var(--weight-regular);
    line-height: 1.1;
  }

  button.selected {
    background: var(--espresso);
    border-color: var(--espresso);
    color: var(--page);
  }

  button.selected.festive {
    border-color: var(--page);
  }

  // A caramel bookmark hangs from the chosen day, as in a paper planner.
  button.selected::after {
    content: '';
    position: absolute;
    top: calc(100% - 6px);
    right: 9px;
    width: 10px;
    height: 20px;
    background: var(--caramel);
    clip-path: polygon(0 0, 100% 0, 100% 100%, 50% 75%, 0 100%);
  }

  button.selected .weekday, button.selected abbr {
    color: var(--foam);
  }

  button.current:not(.selected)::before {
    content: '';
    position: absolute;
    right: 6px;
    top: 6px;
    background: var(--roast);
    width: 5px;
    height: 5px;
    border-radius: 50%;
  }

  i {
    width: 4px;
    height: 4px;
    border-radius: 50%;
  }

  i.occupied {
    background: var(--roast);
  }

  .selected i.occupied {
    background: var(--caramel);
  }
}
</style>
