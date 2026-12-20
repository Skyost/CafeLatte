<script setup lang="ts">
import { hiddenInAgenda } from '#shared/lesson-visibility'
import { timetableNotice, timetableTitle } from '#shared/planner'
import { hasLessonContent } from '#shared/journal-blocks'
import { Plus } from '@lucide/vue'
import type { AgendaHoliday } from '@cafe-latte/web/notebook'
import type { PlannerItem } from '~/composables/useWorkspace'
import { dateKey, eventsForDate, formatDate, hour, plusDays } from '~/utils/planner'

const props = defineProps<{
  dates: Date[]
  selected: Date
  items: PlannerItem[]
  holidayFor: (day: Date) => AgendaHoliday
  /** Entry open beside the week in the journal editing layout. */
  activeId?: string
}>()
defineEmits<{ edit: [PlannerItem], prepare: [PlannerItem], add: [Date], day: [Date] }>()
const scroller = useTemplateRef('scroller')
function showSelectedDay() {
  const container = scroller.value
  const column = container?.querySelector<HTMLElement>('[data-selected]')
  if (!container || !column || container.scrollWidth === container.clientWidth) {
    return
  }
  const offset = column.getBoundingClientRect().left - container.getBoundingClientRect().left
  container.scrollLeft += offset - (container.clientWidth - column.offsetWidth) / 2
}
onMounted(showSelectedDay)
watch(() => dateKey(props.selected), showSelectedDay, { flush: 'post' })

// Shortest height given to an entry, so that the title of a task or a brief event fits.
const minimumSlotMinutes = 30

// Split overlapping periods into lanes. Periods crossing midnight are clipped to each day.
function layout(day: Date) {
  const midnight = new Date(day).setHours(0, 0, 0, 0),
    next = plusDays(new Date(midnight), 1).getTime()
  const minute = (time: number) =>
    time <= midnight ? 0 : time >= next ? 1440 : new Date(time).getHours() * 60 + new Date(time).getMinutes()
  const slots = eventsForDate(props.items, day).map((item) => {
    const start = minute(Date.parse(item.data.start!))
    return {
      item,
      title: timetableTitle(item.data),
      start,
      end: Math.min(1440, Math.max(start + minimumSlotMinutes, minute(Date.parse(item.data.end || item.data.start!)))),
      lane: 0,
      count: 1
    }
  })
  let cluster: typeof slots = [],
    ends: number[] = []
  function finish() {
    for (const slot of cluster) {
      slot.count = ends.length
    }
    cluster = []
    ends = []
  }
  for (const slot of slots) {
    if (ends.every(end => end <= slot.start)) {
      finish()
    }
    const free = ends.findIndex(end => end <= slot.start)
    slot.lane = free < 0 ? ends.length : free
    ends[slot.lane] = slot.end
    cluster.push(slot)
  }
  finish()
  return slots
}
const days = computed(() => props.dates.map(date => ({ date, holiday: props.holidayFor(date), slots: layout(date) })))
// When the entire week has one subject, lead with the class to distinguish adjacent lessons.
const sharedSubject = computed(() => {
  const lessons = days.value.flatMap(day => day.slots.filter(slot => slot.item.data.kind === 'lesson'))
  return lessons.length > 1 && lessons.every(slot => slot.title === lessons[0]!.title && slot.item.data.group)
    ? lessons[0]!.title
    : undefined
})
const first = computed(() =>
  Math.floor(Math.min(8 * 60, ...days.value.flatMap(d => d.slots.map(s => s.start))) / 60)
)
const last = computed(() =>
  Math.ceil(Math.max(18 * 60, ...days.value.flatMap(d => d.slots.map(s => s.end))) / 60)
)
const hours = computed(() => Array.from({ length: last.value - first.value }, (_, i) => first.value + i))
</script>

<template>
  <div
    ref="scroller"
    class="week-scroll"
    role="region"
    tabindex="0"
    aria-label="Emploi du temps hebdomadaire"
  >
    <div
      v-if="sharedSubject"
      class="week-subject"
    >
      {{ sharedSubject }}
    </div>
    <div
      class="week-table"
      :class="{
        annotated: days.some(d => d.holiday.vacation || d.holiday.publicHoliday),
        overlapping: days.some(d => d.holiday.vacation && d.holiday.publicHoliday),
      }"
      :style="{ '--hours': hours.length, '--days': days.length }"
    >
      <div class="time-axis">
        <div class="day-head" />
        <span
          v-for="h in hours"
          :key="h"
        >{{ h }} h</span>
      </div>
      <div
        v-for="d in days"
        :key="dateKey(d.date)"
        :class="{ vacation: d.holiday.vacation, festive: d.holiday.publicHoliday }"
        :data-selected="dateKey(d.date) === dateKey(selected) ? '' : undefined"
      >
        <div class="day-head">
          <div class="day-actions">
            <button
              type="button"
              @click="$emit('day', d.date)"
            >
              {{ formatDate(d.date, { weekday: 'short', day: 'numeric' }) }}
            </button>
            <button
              type="button"
              :aria-label="'Ajouter le ' + formatDate(d.date, { dateStyle: 'full' })"
              @click="$emit('add', d.date)"
            >
              <Plus :size="13" />
            </button>
          </div>
          <small
            v-if="d.holiday.vacation"
            class="holiday-label vacation-label"
            :title="d.holiday.vacation"
          >{{ d.holiday.vacation }}</small>
          <small
            v-if="d.holiday.publicHoliday"
            class="holiday-label festive-label"
            :title="'Jour férié · ' + d.holiday.publicHoliday"
          >{{ d.holiday.publicHoliday }}</small>
        </div>
        <div class="day-track">
          <button
            v-for="s in d.slots"
            :key="s.item.id"
            type="button"
            :data-lesson-id="s.item.data.kind === 'lesson' ? s.item.id : undefined"
            class="period"
            :class="[s.item.data.kind, { cancelled: s.item.data.sourceStatus === 'cancelled', filled: hasLessonContent(s.item.data), active: s.item.id === activeId }]"
            :aria-current="s.item.id === activeId ? 'true' : undefined"
            :style="{
              top: ((s.start / 60 - first) * 100) / hours.length + '%',
              height: (((s.end - s.start) / 60) * 100) / hours.length + '%',
              left: (s.lane * 100) / s.count + '%',
              width: 100 / s.count + '%',
            }"
            :title="[hiddenInAgenda(s.item) ? 'Cours masqué' : '', timetableNotice(s.item.data), s.title, s.item.data.group, s.item.data.location, hasLessonContent(s.item.data) ? 'Contenu saisi' : ''].filter(Boolean).join('\n')"
            @click="$emit('edit', s.item)"
            @pointerenter="$emit('prepare', s.item)"
            @focus="$emit('prepare', s.item)"
          >
            <span
              v-if="timetableNotice(s.item.data)"
              class="period-status"
            >{{ timetableNotice(s.item.data) }}</span>
            <strong v-if="sharedSubject && s.item.data.kind === 'lesson'"><span class="sr-only">{{ s.title }} </span>{{ s.item.data.group }}</strong>
            <strong v-else>{{ s.title }}</strong>
            <small>{{ hour(s.item.data.start!)
            }}<span
              v-if="s.item.data.end"
              class="period-end"
            > – {{ hour(s.item.data.end) }}</span></small>
            <span v-if="hiddenInAgenda(s.item)">Cours masqué</span>
            <span class="period-details">
              <span
                v-if="s.item.data.group && !(sharedSubject && s.item.data.kind === 'lesson')"
                class="period-group"
              >{{ s.item.data.group }}</span>
              <span v-if="s.item.data.location">{{ s.item.data.location }}</span>
            </span>
            <span
              v-if="hasLessonContent(s.item.data)"
              class="sr-only"
            >Contenu saisi</span>
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped lang="scss">
.week-scroll {
  overflow-x: auto;
  border-end-start-radius: inherit;
  border-end-end-radius: inherit;
}

.week-subject {
  position: sticky;
  inset-inline-start: 0;
  padding: var(--space-2) var(--space-3);
  font-size: var(--text-sm);
  color: var(--muted);
  border-bottom: 1px solid var(--line);
}

.week-table {
  --hour: 4.25rem;

  display: grid;
  grid-template-columns: 3rem repeat(var(--days), minmax(var(--week-day-width, 6.5rem), 1fr));

  &.annotated .day-head {
    height: 4.25rem;
    justify-content: flex-start;
    padding-top: var(--space-2);
  }

  &.overlapping .day-head {
    height: 5.25rem;
  }

  .day-actions {
    display: flex;
    align-items: center;
  }

  .holiday-label {
    max-width: 100%;
    padding-inline: var(--space-1);
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
    color: var(--roast);
    font-size: var(--text-xs);
  }

  .vacation {
    --track-surface: var(--vacation-surface);
  }

  .festive {
    --track-surface: var(--accent-tint);
  }

  .vacation-label {
    max-width: calc(100% - var(--space-2));
    padding: .08rem var(--space-2);
    border-radius: var(--radius-xs);
    background: var(--vacation-surface);
    color: var(--vacation-mark);
    font-weight: var(--weight-semibold);
  }

  .festive-label {
    font-weight: var(--weight-bold);
  }

  .day-head {
    container-type: inline-size;
    min-width: 0;
    flex-direction: column;
    height: 3rem;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 0.15rem;
    border-bottom: 1px solid var(--line);
    background: var(--page);

    button {
      min-height: 30px;
      border-radius: var(--radius-xs);
      color: var(--espresso);

      &:hover {
        background: var(--foam);
      }
    }
  }

  // The selected day is marked like a notebook page: a caramel bookmark ribbon over a milk-tinted column.
  [data-selected] .day-head {
    position: relative;
    background: var(--foam);
    box-shadow: inset 0 -2px var(--espresso);

    &::after {
      content: '';
      position: absolute;
      top: 0;
      right: 10px;
      width: 12px;
      height: 2.4rem;
      background: var(--caramel);
      clip-path: polygon(0 0, 100% 0, 100% 100%, 50% 80%, 0 100%);
      pointer-events: none;
    }
  }

  [data-selected]:not(.vacation, .festive) {
    --track-surface: var(--paper);
  }

  // Keep the add control clear of the bookmark in the side-by-side editor.
  @container (width < 8rem) {
    .vacation-label {
      padding-inline: var(--space-1);
    }

    [data-selected] .day-actions {
      padding-inline-end: var(--space-3);
    }
  }

  .time-axis {
    position: sticky;
    left: 0;
    z-index: 1;
    background: var(--page);

    small,
    span {
      display: block;
      height: var(--hour);
      text-align: center;
      color: var(--muted);
      font-size: var(--text-sm);
    }
  }

  .day-track {
    position: relative;
    height: calc(var(--hours) * var(--hour));
    border-left: 1px solid var(--line);
    background: repeating-linear-gradient(
      to bottom,
      var(--track-surface, var(--page)) 0 calc(var(--hour) - 1px),
      var(--line) calc(var(--hour) - 1px) var(--hour)
    );
  }

  .period {
    container-type: size;
    position: absolute;
    display: flex;
    align-items: flex-start;
    flex-direction: column;
    overflow: hidden;
    padding: var(--space-1);
    border: 1px solid var(--page);
    border-left: 3px solid var(--roast);
    border-radius: var(--radius-sm);
    text-align: left;
    line-height: 1.15;
    font-size: var(--text-sm);
    background: var(--latte);
    color: var(--espresso);

    small {
      white-space: nowrap;
    }

    strong {
      max-width: 100%;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
      flex-shrink: 0;
    }

    small,
    span {
      font-size: var(--text-xs);
      color: inherit;
    }

    // Imported councils and personal events share the same appearance.
    &.meeting,
    &.council {
      background: var(--espresso);
      border-left-color: var(--caramel);
      color: var(--foam);
    }

    .period-status {
      font-weight: var(--weight-bold);
    }

    // Share the height left after three lines of text without crowding shorter slots.
    strong:first-child + small,
    strong:first-child + small + .period-details {
      margin-block-start: clamp(0px, (100cqh - 2.75rem) / 2, var(--space-1));
    }

    .period-details {
      display: flex;
      align-items: flex-start;
      gap: var(--space-1) var(--space-2);
      max-inline-size: 100%;

      span {
        max-inline-size: 100%;
        white-space: nowrap;
        overflow: hidden;
        text-overflow: ellipsis;
      }

      .period-group {
        flex: none;
        font-weight: var(--weight-semibold);
      }
    }

    // Keep room for the name in narrow columns. A tall slot can take another line.
    @container (height >= 4rem) {
      .period-details {
        flex-wrap: wrap;
      }
    }

    @container (width < 7rem) and (height < 4rem) {
      .period-details {
        column-gap: var(--space-1);
      }
    }

    // Side-by-side cancellations may leave room for the start time only.
    @container (width < 5rem) {
      .period-end,
      .period-status ~ small {
        display: none;
      }

      .period-status {
        display: -webkit-box;
        -webkit-box-orient: vertical;
        -webkit-line-clamp: 2;
        max-width: 100%;
        overflow: hidden;
      }

      .period-status ~ .period-details {
        display: none;
      }
    }

    // A folded corner, like the dog-ear of a page already written on. It takes no room from the text.
    &.filled::after {
      content: '';
      position: absolute;
      top: 0;
      right: 0;
      width: 0.45rem;
      height: 0.45rem;
      background: var(--caramel);
      clip-path: polygon(0 0, 100% 0, 100% 100%);
    }

    &.cancelled {
      border-left-style: dashed;
      background: var(--foam);

      strong {
        text-decoration: line-through;
      }
    }

    // The lesson open in the journal editor stands out like a page held open.
    &.active {
      z-index: 1;
      border-color: var(--espresso);
      border-left-color: var(--caramel);
      box-shadow: 0 0 0 1px var(--espresso), 0 6px 16px color-mix(in srgb, var(--shadow) 18%, transparent);
    }

    &:focus-visible {
      z-index: 2;
    }
  }
}
</style>
