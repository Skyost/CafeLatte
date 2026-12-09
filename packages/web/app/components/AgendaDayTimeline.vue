<script setup lang="ts" generic="T extends AgendaEntry">
import { BookOpen, CalendarDays, Check, ChevronRight, MapPin } from '@lucide/vue'
import { kindNames, type AgendaEntry } from '@cafe-latte/web/notebook'
import { h } from 'vue'

const props = defineProps<{
  /** Local day defining the morning boundary for events that span midnight. */
  day: Date
  /** Rows for the selected day in the order to preserve within each part of the day. */
  entries: T[]
  /** Supplied by the editable notebook. Demo rows are ordinary text. */
  open?: (entry: T) => void
  /** Called when an entry is about to be opened, on hover or keyboard focus. */
  prepare?: (entry: T) => void
}>()
const clock = new Intl.DateTimeFormat('fr-FR', { hour: '2-digit', minute: '2-digit' })
const services = computed(() => {
  const midnight = new Date(props.day).setHours(0, 0, 0, 0)
  const groups = ['Matinée', 'Après-midi', 'Soirée'].map(name => ({ name, entries: [] as T[] }))
  for (const entry of props.entries) {
    const start = new Date(entry.start)
    // An entry carried over from the previous day opens the morning.
    const hour = start.getTime() < midnight ? 0 : start.getHours()
    groups[hour < 12 ? 0 : hour < 18 ? 1 : 2]!.entries.push(entry)
  }
  return groups.filter(group => group.entries.length)
})
</script>

<template>
  <div class="timeline">
    <section
      v-for="service in services"
      :key="service.name"
      class="timeline-service"
      :aria-label="service.name"
    >
      <h3 aria-hidden="true">
        {{ service.name }}
      </h3>
      <!-- A native button keeps the row keyboard-accessible without resolving to OpenVue's primary Button. -->
      <component
        :is="open ? h('button') : 'div'"
        v-for="entry in service.entries"
        :key="entry.id"
        :type="open ? 'button' : undefined"
        :data-lesson-id="open && entry.kind === 'lesson' ? entry.id : undefined"
        class="timeline-row"
        :class="{ cancelled: entry.cancelled }"
        v-on="open ? { click: () => open?.(entry), pointerenter: () => prepare?.(entry), focus: () => prepare?.(entry) } : {}"
      >
        <span class="time-block">
          <strong>{{ clock.format(new Date(entry.start)) }}</strong>
          <small v-if="entry.end">{{ clock.format(new Date(entry.end)) }}</small>
        </span>
        <span
          class="timeline-mark"
          :class="entry.kind"
        />
        <span class="event-body">
          <span
            class="kind"
            :class="entry.kind"
          >
            <component
              :is="entry.kind === 'lesson' ? BookOpen : entry.kind === 'task' ? Check : CalendarDays"
              :size="13"
            />
            {{ entry.category || kindNames[entry.kind] }}
            <span
              v-if="entry.filled"
              class="filled"
            ><Check :size="12" />Contenu saisi</span>
          </span>
          <strong class="event-title">{{ entry.title }}</strong>
          <span
            v-if="entry.notice"
            class="source-flag"
          >{{ entry.notice }}</span>
          <small v-if="entry.school || entry.group || entry.location">
            <span v-if="entry.school">{{ entry.school }}</span>
            <span v-if="entry.group">{{ entry.group }}</span>
            <span v-if="entry.location"><MapPin :size="13" />{{ entry.location }}</span>
          </small>
          <span v-if="entry.hidden">Cours masqué</span>
          <strong v-if="entry.lessonTitle">{{ entry.lessonTitle }}</strong>
          <span
            v-if="entry.summary"
            class="lesson-summary"
          >{{ entry.summary }}</span>
          <small
            v-if="entry.work?.length"
            class="lesson-assignment"
          >
            <strong>Travail à faire</strong>
            <span
              v-for="(task, n) in entry.work"
              :key="n"
              class="assignment-line"
            >
              {{ task.text }}<template v-if="task.due">, pour le {{ task.due }}</template>
            </span>
          </small>
        </span>
        <ChevronRight
          v-if="open"
          class="row-arrow"
          :size="17"
        />
      </component>
    </section>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.timeline {
  padding: 0 var(--space-5);
}

.timeline-service > h3 {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-4) 2px 2px;
  font-family: var(--serif);
  font-weight: var(--weight-regular);
  font-size: var(--text-body);
  color: var(--crema);

  &::after {
    content: '';
    flex: 1;
    border-top: 1px solid var(--line);
  }
}

.timeline-row {
  width: 100%;
  display: grid;
  grid-template-columns: 52px 5px minmax(0, 1fr) auto;
  gap: var(--space-3);
  align-items: center;
  text-align: left;
  padding: var(--space-4) 2px;
  border-bottom: 1px solid var(--line);
}

.timeline-row:last-child {
  border-bottom: 0;
}

button.timeline-row:hover {
  background: var(--panel-tint);
}

.time-block,
.event-body {
  display: grid;
  gap: var(--space-1);
  min-width: 0;
}

.time-block {
  font-variant-numeric: tabular-nums;
  align-self: start;

  strong {
    font-size: var(--text-control);
  }

  small {
    font-size: var(--text-xs);
  }
}

.timeline-mark {
  width: 4px;
  align-self: stretch;
  border-radius: 3px;
  background: color-mix(in srgb, var(--roast) 38%, var(--latte));

  &.meeting,
  &.council {
    background: var(--espresso);
  }

  &.task {
    background: color-mix(in srgb, var(--crema) 53%, var(--latte));
  }
}

.event-body strong {
  overflow-wrap: anywhere;
  font-size: var(--text-body);
}

.kind,
.event-body small,
.event-body small span {
  display: flex;
  gap: var(--space-1);
  align-items: center;
}

.kind {
  color: var(--roast);
  font-size: var(--text-xs);
  font-weight: var(--weight-semibold);

  &.meeting,
  &.council,
  &.task {
    color: var(--crema);
  }
}

.filled {
  display: inline-flex;
  gap: var(--space-1);
  align-items: center;
  margin-left: var(--space-1);
  padding: 1px var(--space-2) 1px var(--space-1);
  border-radius: var(--radius-pill);
  background: var(--foam);
  color: var(--roast);
  font-weight: var(--weight-semibold);
}

.event-body small {
  gap: var(--space-3);
  flex-wrap: wrap;
}

.row-arrow {
  color: var(--muted);
}

.timeline-row.cancelled .event-title {
  text-decoration: line-through;
}

.source-flag {
  width: fit-content;
  padding: 2px var(--space-2);
  border-radius: var(--radius-xs);
  background: var(--foam);
  color: var(--roast);
  font-weight: var(--weight-semibold);
  font-size: var(--text-xs);
}

.lesson-summary,
.lesson-assignment {
  overflow: hidden;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  white-space: pre-line;
  color: var(--roast-dark);
  font-size: var(--text-md);
}

.event-body .lesson-assignment {
  display: block;
  overflow-wrap: anywhere;
}

.lesson-assignment strong {
  display: inline;
  margin-right: 0.4em;
  font: inherit;
  font-weight: var(--weight-bold);
}

.assignment-line {
  display: block;

  &::before {
    content: '• ';
  }
}

@media (width <= #{$sm}) {
  .timeline {
    padding: 0 var(--space-3);
  }

  .timeline-row {
    grid-template-columns: 44px 4px minmax(0, 1fr) auto;
    gap: var(--space-2);
  }
}
</style>
