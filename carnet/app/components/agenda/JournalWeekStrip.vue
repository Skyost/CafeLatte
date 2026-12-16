<script setup lang="ts">
import { ChevronLeft, ChevronRight } from '@lucide/vue'
import type { AgendaHoliday } from '@cafe-latte/web/notebook'
import { dateKey, plusDays, weekDays } from '~/utils/planner'

const props = defineProps<{
  /** The selected weekday is retained when jumping across the school year. */
  selected: Date
  /** Distinct from the selection when browsing past or future lessons. */
  today: Date
  /** Reuse the agenda's calendar, including its selected school zone. */
  holidayFor: (date: Date) => AgendaHoliday
}>()
const emit = defineEmits<{ select: [Date] }>()
const rail = useTemplateRef('rail')
const current = computed(() => dateKey(weekDays(props.today)[0]!))
const selectedKey = computed(() => dateKey(weekDays(props.selected)[0]!))
const month = new Intl.DateTimeFormat('fr-FR', { month: 'long' })
const range = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' })

/** The first week contains 1 September. Count local Mondays, including across clock changes. */
const firstMonday = (year: number) => weekDays(new Date(year, 8, 1))[0]!
const year = computed(() => {
  const y = props.selected.getFullYear()
  return props.selected < firstMonday(y) ? y - 1 : y
})
const months = computed(() => {
  const weeks = []
  const end = firstMonday(year.value + 1)
  for (let start = firstMonday(year.value); start < end; start = plusDays(start, 7)) {
    const number: number = weeks.length + 1
    const holidays = weekDays(start).slice(0, 5).map(date => props.holidayFor(date).vacation)
    const vacation = holidays.every(Boolean) ? holidays[0] : undefined
    const label = ['Semaine ' + number, range.formatRange(start, plusDays(start, 6)), vacation].filter(Boolean).join(' — ')
    // Attribute a week straddling a month boundary to the month of its Thursday.
    weeks.push({ start, key: dateKey(start), number, label, vacation, month: month.format(number === 1 ? new Date(year.value, 8, 1) : plusDays(start, 3)) })
  }
  return Object.entries(Object.groupBy(weeks, week => week.month))
})
const before = ref(false), after = ref(false)
function updateBounds() {
  const el = rail.value
  if (el) {
    before.value = el.scrollLeft > 1
    after.value = el.scrollWidth - el.clientWidth - el.scrollLeft > 1
  }
}
/** Scroll just this strip, without moving the open journal or its page. */
function revealSelection() {
  const el = rail.value
  const week = el?.querySelector<HTMLElement>('[aria-pressed="true"]')
  if (el && week && (week.offsetLeft < el.scrollLeft + 16 || week.offsetLeft + week.offsetWidth > el.scrollLeft + el.clientWidth - 16)) {
    el.scrollLeft = week.offsetLeft - (el.clientWidth - week.offsetWidth) / 2
  }
  updateBounds()
}
let observer: ResizeObserver | undefined
onMounted(() => {
  revealSelection()
  observer = new ResizeObserver(revealSelection)
  observer.observe(rail.value!)
})
onUnmounted(() => observer?.disconnect())
watch(selectedKey, revealSelection, { flush: 'post' })
function scroll(direction: number) {
  const el = rail.value
  if (el) {
    el.scrollBy({ left: direction * el.clientWidth * 0.8 })
  }
}
/** One tab stop for the whole year. Arrows preview dates, Enter or Space selects the week. */
function move(event: KeyboardEvent) {
  const buttons = Array.from(rail.value!.querySelectorAll('button'))
  const index = buttons.indexOf(event.target as HTMLButtonElement)
  if (index < 0) {
    return
  }
  const position: Record<string, number> = { ArrowLeft: index - 1, ArrowRight: index + 1, Home: 0, End: buttons.length - 1 }
  const target = position[event.key]
  if (typeof target === 'number') {
    event.preventDefault()
    buttons[target]?.focus()
  }
}
</script>

<template>
  <div class="journal-weeks">
    <Button
      variant="text"
      type="button"
      aria-label="Voir les semaines précédentes"
      :disabled="!before"
      @click="scroll(-1)"
    >
      <template #icon>
        <ChevronLeft :size="17" />
      </template>
    </Button>
    <div
      ref="rail"
      class="week-rail"
      :class="{ before, after }"
      role="group"
      :aria-label="'Semaines de l’année scolaire ' + year + '–' + (year + 1)"
      @scroll="updateBounds"
      @keydown="move"
    >
      <div
        v-for="[name, weeks] in months"
        :key="name"
        class="month"
        :style="{ flexGrow: weeks?.length }"
      >
        <span>{{ name }}</span>
        <div class="weeks">
          <button
            v-for="week in weeks"
            :key="week.key"
            type="button"
            :class="{ vacation: week.vacation, current: week.key === current }"
            :title="week.label"
            :aria-label="week.label"
            :aria-pressed="week.key === selectedKey"
            :aria-current="week.key === current ? 'date' : undefined"
            :tabindex="week.key === selectedKey ? 0 : -1"
            @click="emit('select', plusDays(week.start, (selected.getDay() + 6) % 7))"
          >
            {{ week.number }}
          </button>
        </div>
      </div>
    </div>
    <Button
      variant="text"
      type="button"
      aria-label="Voir les semaines suivantes"
      :disabled="!after"
      @click="scroll(1)"
    >
      <template #icon>
        <ChevronRight :size="17" />
      </template>
    </Button>
  </div>
</template>

<style scoped lang="scss">
.journal-weeks {
  display: flex;
  align-items: center;
  background: var(--page);
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);
  margin-bottom: var(--space-4);
  padding-block: var(--space-2);
}

.week-rail {
  position: relative;
  display: flex;
  flex: 1;
  overflow-x: auto;
  scrollbar-width: none;
  padding-block: var(--space-1);
  overscroll-behavior-inline: contain;
  mask-image: linear-gradient(to right, transparent, black var(--fade-start, 0), black var(--fade-end, 100%), transparent);

  &.before {
    --fade-start: 1rem;
  }

  &.after {
    --fade-end: calc(100% - 1rem);
  }
}

.month {
  padding-inline: var(--space-1);
  text-align: center;
  color: var(--muted);
  font-size: var(--text-xs);
  font-weight: var(--weight-semibold);

  + .month {
    border-left: 1px solid var(--line);
  }

  span {
    display: block;
    text-transform: capitalize;
    margin-bottom: var(--space-1);
  }
}

.weeks {
  display: flex;
  gap: 1px;

  button {
    position: relative;
    flex: 1;
    min-width: 1.5rem;
    min-height: 1.875rem;
    padding: 0;
    border-radius: var(--radius-sm);
    color: var(--espresso);
    font-size: var(--text-sm);
    font-variant-numeric: tabular-nums;
    scroll-margin: var(--space-1);

    @media (pointer: coarse) {
      min-width: 2.25rem;
      min-height: 2.25rem;
    }

    &.vacation {
      background: var(--vacation-surface);
      color: var(--vacation-mark);
    }

    &:hover {
      background: var(--foam);
    }

    &[aria-pressed='true'] {
      background: var(--espresso);
      color: var(--page);
    }

    &.current::after {
      content: '';
      position: absolute;
      bottom: 1px;
      inset-inline: 30%;
      height: 3px;
      border-radius: var(--radius-sm);
      background: var(--caramel);
    }
  }
}

@media (prefers-reduced-motion: no-preference) {
  .week-rail {
    scroll-behavior: smooth;
  }
}
</style>
