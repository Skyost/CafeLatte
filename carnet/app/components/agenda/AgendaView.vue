<script setup lang="ts">
import { hiddenInAgenda } from '#shared/lesson-visibility'
import type { EventClipboardAction } from '~/utils/event-content'
import { nextLesson } from '#shared/next-lesson'
import { timetableTitle } from '#shared/planner'
import { agendaHolidayLabel } from '@cafe-latte/web/notebook'
import { CalendarDays, Eye, EyeOff, File as FileIcon, NotebookPen, Plus, StickyNote, ChevronRight as Next } from '@lucide/vue'
import { openDocumentTab } from '~/utils/document-tab'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { compareSchedule, dateKey, eventsForDate, formatDate, occupiedWeekendDay, plusDays, schoolName, weekDays } from '~/utils/planner'

const props = defineProps<{
  selectedDay?: Date
  items: PlannerItem[]
  toggleTask: (item: PlannerItem, done: boolean) => Promise<void>
  /** Journal editing layout: the week on the left, the open lesson in the editor slot on the right. */
  editing?: boolean
  /** Entry shown in the editor slot. */
  activeId?: string
}>()
const emit = defineEmits<{
  select: [Date | undefined]
  edit: [PlannerItem, addHomework?: boolean]
  clipboard: [PlannerItem, EventClipboardAction]
  prepare: [PlannerItem]
  add: [ItemData['kind'], Date?]
  notes: []
  editing: [boolean]
}>()
const lessonMenu = useTemplateRef('lessonMenu')
// Copy and paste belong to journal editing. Elsewhere, the browser keeps its own menu.
function showLessonMenu(event: MouseEvent | KeyboardEvent) {
  if (!props.editing) {
    return
  }
  const button = event.target instanceof Element ? event.target.closest<HTMLElement>('[data-lesson-id]') : null
  const item = button && props.items.find(i => i.id === button.dataset.lessonId)
  if (item) {
    lessonMenu.value?.show(event, button, item)
  }
}
const range = useAgendaRange()
// The journal editing layout always shows a whole week, whatever the saved day or week choice.
const weekly = computed(() => range.value === 'week' || props.editing)
const { forDay } = useAgendaHolidays()
const showHidden = ref(false)
const hasHidden = computed(() => props.items.some(hiddenInAgenda))
const agendaItems = computed(() => props.items.filter(i => showHidden.value || !hiddenInAgenda(i)))
const weekendPreference = 'cafe-latte.agenda.hide-empty-weekends'
const hideEmptyWeekends = ref(false)
onMounted(() => {
  hideEmptyWeekends.value = localStorage.getItem(weekendPreference) === 'true'
})
watch(hideEmptyWeekends, value => localStorage.setItem(weekendPreference, String(value)), { flush: 'sync' })
/** Use each date's own school year, including when preparing the Monday of the following week. */
function visibleDay(day: Date) {
  return !hideEmptyWeekends.value || (day.getDay() !== 0 && day.getDay() !== 6) || occupiedWeekendDay(day, agendaItems.value)
}
/** Find the first displayed date on or after the requested local date. */
function firstVisibleDay(from: Date) {
  let date = from
  while (!visibleDay(date)) {
    date = plusDays(date, 1)
  }
  return date
}
const today = ref(new Date())
// The default selection only needs the date, even though the next-lesson clock updates every minute.
const localMidnight = computed(() => new Date(today.value.getFullYear(), today.value.getMonth(), today.value.getDate()).getTime())
const day = computed(() => {
  if (props.selectedDay) {
    return props.selectedDay
  }
  const date = new Date(localMidnight.value)
  return weekly.value ? firstVisibleDay(date) : date
})
defineExpose({ day })
const dayHoliday = computed(() => forDay(day.value))
const dates = computed(() => weekDays(day.value))
const weekColumns = computed(() => dates.value.filter(visibleDay))
const hasClasses = computed(() => props.items.some(i => i.data.kind === 'lesson' && i.data.group))
const group = ref('')
const school = ref('')
const schools = computed(() =>
  [...new Set(props.items.flatMap(i => (i.data.schoolPortal ? [i.data.schoolPortal] : [])))].sort()
)
const schoolItems = computed(() =>
  school.value ? props.items.filter(i => i.data.schoolPortal === school.value) : props.items
)
watch(school, () => {
  group.value = ''
}, { flush: 'sync' })
watch(schools, (portals) => {
  if (school.value && (portals.length < 2 || !portals.includes(school.value))) {
    school.value = ''
  }
})
const groups = computed(() =>
  [
    ...new Set(
      schoolItems.value.flatMap(i => (i.data.kind === 'lesson' && i.data.group ? [i.data.group] : []))
    )
  ].sort((a, b) => a.localeCompare(b, 'fr'))
)
watch(groups, (options) => {
  if (group.value && !options.includes(group.value)) {
    group.value = ''
  }
})
const filtered = computed(() => agendaItems.value.filter(i =>
  (!school.value || i.data.schoolPortal === school.value)
  && (!group.value || (i.data.kind === 'lesson' && i.data.group === group.value))))
const journal = computed(() => eventsForDate(filtered.value, day.value))
const history = computed(() =>
  group.value
    ? filtered.value
        .filter(i => i.data.start && dateKey(i.data.start) < dateKey(day.value))
        .sort((a, b) => compareSchedule(a, b, true))
        .slice(0, 6)
    : []
)
const tasks = computed(() =>
  props.items
    .filter(i => i.data.kind === 'task' && !i.data.done)
    .sort((a, b) => (a.data.start || 'z').localeCompare(b.data.start || 'z'))
    .slice(0, 4)
)
const note = computed(() => props.items.find(i => i.data.kind === 'note'))
const nextPreparationDay = computed(() => firstVisibleDay(plusDays(new Date(localMidnight.value), 1)))
const upcoming = computed(() => weekly.value
  ? nextLesson(filtered.value, today.value, dates.value[0], dates.value.at(-1))
  : nextLesson(filtered.value, today.value, day.value))
let clockTimer: ReturnType<typeof setTimeout>
/** Follow timetable boundaries and refresh the clock immediately after the tab regains visibility. */
function updateClock() {
  clearTimeout(clockTimer)
  today.value = new Date()
  if (!document.hidden) {
    clockTimer = setTimeout(updateClock, 60_000 - today.value.getTime() % 60_000)
  }
}
onMounted(() => {
  updateClock()
  document.addEventListener('visibilitychange', updateClock)
})
onUnmounted(() => {
  clearTimeout(clockTimer)
  document.removeEventListener('visibilitychange', updateClock)
})
const monthPicker = useTemplateRef('monthPicker')
/** Resume the automatic selection and recenter a calendar browsed independently. */
async function openToday() {
  emit('select', undefined)
  await nextTick()
  monthPicker.value?.showSelectedMonth()
}
const step = (n: number) => emit('select', plusDays(day.value, n * (weekly.value ? 7 : 1)))
const weekTitle = computed(() => {
  const [a, b] = [weekColumns.value[0]!, weekColumns.value.at(-1)!]
  return (
    'Du '
    + formatDate(a, { day: 'numeric', month: a.getMonth() === b.getMonth() ? undefined : 'long' })
    + ' au '
    + formatDate(b, { day: 'numeric', month: 'long' })
  )
})
const exporting = ref(false), exportError = ref('')
async function exportPdf() {
  if (exporting.value) {
    return
  }
  exporting.value = true
  exportError.value = ''
  const args = [weekly.value ? 'week' as const : 'day' as const, day.value, filtered.value, [school.value && schoolName(school.value), group.value].filter(Boolean).join(' · '),
    weekly.value && hideEmptyWeekends.value ? weekColumns.value : undefined] as const
  try {
    await openDocumentTab('Agenda PDF', async () => {
      const { createAgendaPdf } = await import('~/utils/agenda-pdf')
      return createAgendaPdf(...args)
    })
  }
  catch (error) {
    exportError.value = error instanceof Error && error.name === 'NotAllowedError'
      ? error.message
      : 'Le PDF n’a pas pu être ouvert. Réessayez.'
  }
  finally { exporting.value = false }
}
function openDay(day: Date) {
  if (!props.editing) {
    range.value = 'day'
  }
  emit('select', day)
}
</script>

<template>
  <div
    class="agenda-layout"
    :class="{ weekly, editing }"
    :style="weekly ? { '--week-days': weekColumns.length } : undefined"
  >
    <div
      class="agenda-main"
      @contextmenu="showLessonMenu"
      @keydown.shift.f10="showLessonMenu"
      @keydown.context-menu="showLessonMenu"
    >
      <LessonContextMenu
        ref="lessonMenu"
        @action="(item, action) => emit('clipboard', item, action)"
      />
      <AgendaPeriodControls
        @step="step"
        @today="openToday"
      >
        <SelectButton
          v-if="!editing"
          v-model="range"
          :options="agendaRangeOptions"
          option-label="label"
          option-value="value"
          :allow-empty="false"
          aria-label="Vue de l’agenda"
          class="range"
        />
        <Button
          type="button"
          variant="outlined"
          class="quiet editing-toggle"
          :aria-pressed="!!editing"
          :title="editing ? 'Revenir à l’agenda' : 'Saisir le cahier de textes semaine par semaine'"
          @click="emit('editing', !editing)"
        >
          <NotebookPen
            :size="16"
            aria-hidden="true"
          /><span>{{ editing ? 'Terminer la saisie' : 'Saisie du cahier' }}</span>
        </Button>
      </AgendaPeriodControls>
      <JournalWeekStrip
        v-if="editing"
        :selected="day"
        :today="today"
        :holiday-for="forDay"
        @select="emit('select', $event)"
      />
      <AgendaDayStrip
        v-if="range === 'day' && !editing"
        :dates="dates"
        :holiday-for="forDay"
        :selected="day"
        :today="today"
        :occupied="date => eventsForDate(filtered, date).length > 0"
        @select="emit('select', $event)"
      />
      <AgendaFilters
        v-if="schools.length > 1 || groups.length"
        v-model:school="school"
        v-model:group="group"
        :schools="schools"
        :groups="groups"
        :has-classes="hasClasses"
      />
      <div :class="{ 'journal-editing': editing }">
        <div class="agenda-calendar">
          <AgendaSheet
            :day="day"
            :count="weekly ? undefined : journal.length"
            :title="weekly ? weekTitle : undefined"
            :subtitle="weekly ? formatDate(day, { year: 'numeric' }) : undefined"
            :empty-title="group ? 'Aucun cours pour cette classe' : undefined"
            :date-input="dateKey(day)"
            @select="emit('select', $event)"
          >
            <template #actions>
              <div class="sheet-actions">
                <Button
                  type="button"
                  variant="text"
                  class="visibility-toggle"
                  aria-label="Afficher les cours masqués"
                  :aria-pressed="showHidden"
                  :title="showHidden ? 'Cacher les cours masqués' : hasHidden ? 'Afficher les cours masqués' : 'Aucun cours masqué'"
                  :disabled="!hasHidden && !showHidden"
                  @click="showHidden = !showHidden"
                >
                  <template #icon>
                    <component
                      :is="showHidden ? Eye : EyeOff"
                      :size="19"
                      aria-hidden="true"
                    />
                  </template>
                </Button>
                <Button
                  v-if="!editing"
                  type="button"
                  variant="text"
                  class="agenda-pdf"
                  aria-label="Ouvrir l’agenda en PDF dans un nouvel onglet"
                  :title="exporting ? 'Préparation du PDF…' : 'Ouvrir l’agenda en PDF dans un nouvel onglet'"
                  :disabled="exporting"
                  :aria-busy="exporting"
                  @click="exportPdf"
                >
                  <template #icon>
                    <FileIcon
                      :size="23"
                      :stroke-width="1.5"
                      aria-hidden="true"
                    >
                      <path
                        d="M6.5 18v-6h1.4a1.5 1.5 0 0 1 0 3H6.5 M11 12v6h1c2.6 0 2.6-6 0-6z M16 18v-6h2 M16 15h1.7"
                        stroke-width="1.15"
                      />
                    </FileIcon>
                  </template>
                </Button>
              </div>
            </template>
            <template #notice>
              <p
                v-if="!weekly && (dayHoliday.vacation || dayHoliday.publicHoliday)"
                class="day-holiday"
                :class="{ vacation: dayHoliday.vacation }"
              >
                <CalendarDays
                  :size="16"
                  aria-hidden="true"
                />
                {{ agendaHolidayLabel(dayHoliday) }}
              </p>
              <LatteMessage
                v-if="exportError"
                severity="error"
              >
                {{ exportError }}
              </LatteMessage>
            </template>
            <template #empty>
              <p>Ajoutez un cours ou un événement à votre agenda.</p>
              <Button
                variant="outlined"
                @click="emit('add', 'lesson', day)"
              >
                <Plus :size="16" />Ajouter à l’agenda
              </Button>
            </template>
            <DayTimeline
              v-if="!weekly"
              :day="day"
              :items="journal"
              :show-school="schools.length > 1"
              @edit="emit('edit', $event)"
              @prepare="emit('prepare', $event)"
            />
            <WeekTimetable
              v-else
              :selected="day"
              :dates="weekColumns"
              :holiday-for="forDay"
              :items="filtered"
              :active-id="editing ? activeId : undefined"
              @edit="emit('edit', $event)"
              @prepare="emit('prepare', $event)"
              @add="emit('add', 'lesson', $event)"
              @day="openDay"
            />
          </AgendaSheet>
          <AgendaOption
            v-if="weekly"
            v-model="hideEmptyWeekends"
          >
            Masquer les jours de week-end libres toute l’année
          </AgendaOption>
        </div>
        <div
          v-if="editing"
          class="journal-page"
        >
          <slot name="editor" />
        </div>
      </div>
      <details
        v-if="history.length && !editing"
        class="class-history"
      >
        <summary>Séances précédentes de {{ group }}</summary>
        <button
          v-for="lesson in history"
          :key="lesson.id"
          class="note-link"
          @click="emit('edit', lesson)"
          @pointerenter="emit('prepare', lesson)"
          @focus="emit('prepare', lesson)"
        >
          <small>{{ formatDate(lesson.data.start!, { day: 'numeric', month: 'long' }) }}</small>{{
            timetableTitle(lesson.data)
          }}
        </button>
      </details>
    </div>
    <aside
      v-if="!editing"
      class="agenda-aside"
      aria-label="Calendrier et pense-bête"
    >
      <MonthPicker
        ref="monthPicker"
        :holiday-for="forDay"
        :day="day"
        :items="agendaItems"
        @select="emit('select', $event)"
      />
      <div class="agenda-tools">
        <section class="memo-card">
          <div class="memo-head">
            <StickyNote :size="19" />
            <h3>Pense-bête</h3>
            <Button
              variant="text"
              size="small"
              aria-label="Ajouter une tâche"
              @click="emit('add', 'task')"
            >
              <template #icon>
                <Plus :size="17" />
              </template>
            </Button>
          </div>
          <div
            v-if="tasks.length"
            class="quick-tasks"
          >
            <div
              v-for="task in tasks"
              :key="task.id"
            >
              <TaskCheckbox
                :done="!!task.data.done"
                :label="task.data.title"
                :save="done => toggleTask(task, done)"
              /><button
                class="note-link"
                @click="emit('edit', task)"
              >
                {{ task.data.title }}
              </button>
            </div>
          </div>
          <button
            v-if="note"
            class="note-link note-excerpt"
            @click="emit('edit', note)"
          >
            {{ note.data.title }}
          </button>
          <p v-if="!tasks.length && !note">
            Gardez vos tâches et vos notes à portée de main.
          </p>
          <Button
            variant="link"
            @click="emit('notes')"
          >
            Ouvrir le pense-bête<Next :size="15" />
          </Button>
        </section>
        <div
          v-if="weekly || upcoming"
          class="agenda-brief"
        >
          <NextLessonCard
            v-if="upcoming"
            :key="upcoming.item.id"
            :item="upcoming.item"
            :current="upcoming.current"
            :today="today"
            @edit="emit('edit', upcoming.item, $event)"
          />
          <WeekPreparation
            v-if="weekly"
            :week="weekColumns"
            :next-day="nextPreparationDay"
            :today="today"
            :items="filtered"
          />
        </div>
      </div>
    </aside>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.range {
  margin-inline-start: auto;
}

.editing-toggle {
  min-height: 38px;
  padding: var(--space-2) var(--space-4);

  svg {
    flex: none;
  }

  &[aria-pressed='true'] {
    margin-inline-start: auto;
    border-color: var(--espresso);
    background: var(--foam);
    color: var(--espresso);
  }
}

// Like the journal tab of a school timetable: the week stays in view while the lesson is written beside it.
.agenda-layout.editing {
  display: block;
}

.journal-editing {
  // Seven narrow days fit beside the editor without scrolling sideways.
  --week-day-width: 3.9rem;

  display: grid;
  grid-template-columns: minmax(0, 1.1fr) minmax(24rem, 1fr);
  gap: clamp(var(--space-4), 2vw, 30px);
  align-items: start;

  > .agenda-calendar {
    position: sticky;
    top: var(--space-4);
  }
}

.journal-page {
  min-width: 0;
}

.agenda-layout {
  display: grid;
  grid-template-columns: minmax(0, 1fr) clamp(218px, 22vw, 290px);
  gap: clamp(var(--space-4), 2vw, 30px);
  align-items: start;

  // Keep the side column whenever the visible teaching days fit alongside it.
  &.weekly {
    --week-day-width: 6rem;

    display: flex;
    flex-wrap: wrap;

    .agenda-main {
      flex: 999 1 calc(3.2rem + var(--week-days) * var(--week-day-width));
    }

    .agenda-aside {
      flex: 1 1 clamp(14rem, 18vw, 18.125rem);
    }
  }
}

.agenda-main,
.agenda-aside {
  min-width: 0;
}

.agenda-aside,
.agenda-tools {
  min-width: 0;
  display: grid;
  gap: var(--space-5);
}

.agenda-aside {
  --card-inset: 1rem;

  grid-template-columns: repeat(auto-fit, minmax(min(100%, 14rem), 1fr));
  align-items: start;
}

.agenda-brief {
  container-type: inline-size;
  min-width: 0;
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);
  background: var(--page);
}

.memo-card {
  background: var(--accent-tint);
  border-color: var(--latte);
  padding: var(--card-inset);
  color: var(--roast);

  p {
    margin: var(--space-3) 0 var(--space-2);
    color: var(--muted);
    font-size: var(--text-md);
  }
}

.memo-head h3 {
  font: 400 var(--card-title) var(--serif);
}

.memo-card .text-button {
  margin-top: var(--space-2);
  color: var(--roast);
  font-size: var(--text-md);
}

.quick-tasks {
  padding: var(--space-2) 0;

  > div {
    padding: var(--space-1) 0;
  }
}

.note-excerpt {
  display: block;
}

.sheet-actions {
  display: flex;
  flex-shrink: 0;
  gap: 2px;
  margin-inline-start: auto;
}

.day-holiday {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: var(--space-3) var(--space-5);
  background: var(--accent-tint);
  color: var(--roast);
  font-size: var(--text-md);
}

.day-holiday.vacation {
  background: var(--vacation-surface);
  color: var(--vacation-mark);
}

.visibility-toggle[aria-pressed='true'] {
  color: var(--espresso);
  background: var(--foam);
}

@media (width <= #{$xl}) {
  .agenda-layout {
    grid-template-columns: minmax(0, 1fr) 218px;
    gap: var(--space-4);
  }

  .agenda-aside,
  .agenda-tools {
    --card-inset: .8rem;

    gap: var(--space-4);
  }
}

@media (width <= #{$lg}) {
  .agenda-layout,
  .agenda-layout.weekly {
    display: grid;
    grid-template-columns: minmax(0, 1fr);
  }

  // Writing beside the week needs a wide screen. A window narrowed while writing keeps the page
  // under the week, and the way out.
  .editing-toggle[aria-pressed='false'] {
    display: none;
  }

  .journal-editing {
    grid-template-columns: minmax(0, 1fr);

    > .agenda-calendar {
      position: static;
    }
  }
}

@media (width <= #{$compact}) {
  .agenda-layout {
    gap: var(--space-4);
  }
}

@media (width <= #{$sm}) {
  .agenda-aside {
    grid-template-columns: 1fr;
  }

  .agenda-main {
    :deep(.week-strip) {
      gap: var(--space-1);
      margin-bottom: var(--space-3);

      button {
        padding: var(--space-2) 1px var(--space-1);
        border-radius: var(--radius-sm);
      }

      button strong {
        font-size: var(--text-xl);
      }

      button abbr {
        font-size: var(--text-xs);
      }
    }
  }

}

.class-history {
  margin: var(--space-4) 0;

  summary {
    cursor: pointer;
  }

  button {
    display: block;
    padding: var(--space-2) 0;
  }

  small {
    margin-right: var(--space-3);
  }
}
</style>
