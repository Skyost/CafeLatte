<script setup lang="ts">
import { agendaHolidayLabel } from '@cafe-latte/base/notebook'
import { CalendarDays, Eye, EyeOff, File as FileIcon, Plus, StickyNote, ChevronRight as Next } from '@lucide/vue'
import { publicHolidayTerritories } from '#shared/public-holidays'
import LatteDialog from '~/components/ui/LatteDialog.vue'
import { openDocumentTab } from '~/utils/document-tab'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { dateKey, eventsForDate, formatDate, occupiedWeekendDay, plusDays, schoolName, weekDays } from '~/utils/planner'

const props = defineProps<{ day: Date, items: PlannerItem[] }>()
const emit = defineEmits<{
  select: [Date]
  edit: [PlannerItem]
  add: [ItemData['kind'], Date?]
  notes: []
  toggle: [PlannerItem]
}>()
const range = useAgendaRange()
const { zone, zones, selection, automaticTerritory, status: schoolStatus, publicStatus, forDay } = useAgendaHolidays()
const calendarSettings = ref(false)
const dayHoliday = computed(() => forDay(props.day))
const dates = computed(() => weekDays(props.day))
const showHidden = ref(false)
const hasHidden = computed(() => props.items.some(i => i.data.hidden || i.hiddenByRule))
const agendaItems = computed(() => props.items.filter(i => showHidden.value || !(i.data.hidden || i.hiddenByRule)))
const weekendPreference = 'cafe-latte.agenda.hide-empty-weekends'
const hideEmptyWeekends = ref(false)
onMounted(() => {
  hideEmptyWeekends.value = localStorage.getItem(weekendPreference) === 'true'
})
watch(hideEmptyWeekends, value => localStorage.setItem(weekendPreference, String(value)), { flush: 'sync' })
const weekColumns = computed(() => hideEmptyWeekends.value
  ? dates.value.filter((day, index) => index < 5 || occupiedWeekendDay(day, agendaItems.value))
  : dates.value)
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
  if (school.value && (portals.length < 2 || !portals.includes(school.value))) school.value = ''
})
const groups = computed(() =>
  [
    ...new Set(
      schoolItems.value.flatMap(i => (i.data.kind === 'lesson' && i.data.group ? [i.data.group] : []))
    )
  ].sort((a, b) => a.localeCompare(b, 'fr'))
)
watch(groups, (options) => {
  if (group.value && !options.includes(group.value)) group.value = ''
})
const filtered = computed(() => agendaItems.value.filter(i =>
  (!school.value || i.data.schoolPortal === school.value)
  && (!group.value || (i.data.kind === 'lesson' && i.data.group === group.value))))
const journal = computed(() => eventsForDate(filtered.value, props.day))
const history = computed(() =>
  group.value
    ? filtered.value
        .filter(i => i.data.start && dateKey(i.data.start) < dateKey(props.day))
        .sort((a, b) => Date.parse(b.data.start!) - Date.parse(a.data.start!))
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
const today = new Date()
const step = (n: number) => emit('select', plusDays(props.day, n * (range.value === 'day' ? 1 : 7)))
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
  if (exporting.value) return
  exporting.value = true
  exportError.value = ''
  const args = [range.value, props.day, filtered.value, [school.value && schoolName(school.value), group.value].filter(Boolean).join(' · '),
    range.value === 'week' && hideEmptyWeekends.value ? weekColumns.value : undefined] as const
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
  range.value = 'day'
  emit('select', day)
}
</script>

<template>
  <div
    class="agenda-layout"
    :class="{ weekly: range === 'week' }"
  >
    <div class="agenda-main">
      <AgendaPeriodControls
        @step="step"
        @today="emit('select', new Date())"
      >
        <div class="seg range">
          <button
            :class="{ selected: range === 'day' }"
            :aria-pressed="range === 'day'"
            @click="range = 'day'"
          >
            Jour
          </button><button
            :class="{ selected: range === 'week' }"
            :aria-pressed="range === 'week'"
            @click="range = 'week'"
          >
            Semaine
          </button>
        </div>
      </AgendaPeriodControls>
      <AgendaDayStrip
        v-if="range === 'day'"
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
      <AgendaSheet
        :day="day"
        :count="range === 'day' ? journal.length : undefined"
        :title="range === 'week' ? weekTitle : undefined"
        :subtitle="range === 'week' ? formatDate(day, { year: 'numeric' }) : undefined"
        :empty-title="group ? 'Aucun cours pour cette classe' : undefined"
        :date-input="dateKey(day)"
        @select="emit('select', $event)"
      >
        <template #actions>
          <div class="sheet-actions">
            <button
              type="button"
              class="icon-button visibility-toggle"
              aria-label="Afficher les cours masqués"
              :aria-pressed="showHidden"
              :title="showHidden ? 'Cacher les cours masqués' : hasHidden ? 'Afficher les cours masqués' : 'Aucun cours masqué'"
              :disabled="!hasHidden && !showHidden"
              @click="showHidden = !showHidden"
            >
              <component
                :is="showHidden ? Eye : EyeOff"
                :size="19"
                aria-hidden="true"
              />
            </button>
            <button
              type="button"
              class="icon-button agenda-pdf"
              aria-label="Ouvrir l’agenda en PDF dans un nouvel onglet"
              :title="exporting ? 'Préparation du PDF…' : 'Ouvrir l’agenda en PDF dans un nouvel onglet'"
              :disabled="exporting"
              :aria-busy="exporting"
              @click="exportPdf"
            >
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
            </button>
          </div>
        </template>
        <template #notice>
          <p
            v-if="range === 'day' && (dayHoliday.vacation || dayHoliday.publicHoliday)"
            class="day-holiday"
            :class="{ vacation: dayHoliday.vacation }"
          >
            <CalendarDays
              :size="16"
              aria-hidden="true"
            />
            {{ agendaHolidayLabel(dayHoliday) }}
          </p>
          <p
            v-if="exportError"
            class="alert"
            role="alert"
          >
            {{ exportError }}
          </p>
        </template>
        <template #empty>
          <p>Ajoutez un cours ou un événement à votre agenda.</p>
          <button
            class="button"
            @click="emit('add', 'lesson', day)"
          >
            <Plus :size="16" />Ajouter à l’agenda
          </button>
        </template>
        <DayTimeline
          v-if="range === 'day'"
          :day="day"
          :items="journal"
          :show-school="schools.length > 1"
          @edit="emit('edit', $event)"
        />
        <WeekTimetable
          v-else
          :selected="day"
          :dates="weekColumns"
          :holiday-for="forDay"
          :items="filtered"
          @edit="emit('edit', $event)"
          @add="emit('add', 'lesson', $event)"
          @day="openDay"
        />
      </AgendaSheet>
      <div class="calendar-options">
        <label
          v-if="range === 'week'"
          class="check-label weekend-option"
        >
          <input
            v-model="hideEmptyWeekends"
            type="checkbox"
          > Masquer les jours de week-end libres toute l’année
        </label>
        <button
          type="button"
          class="text-button"
          aria-haspopup="dialog"
          @click="calendarSettings = true"
        >
          <CalendarDays :size="15" />{{ zone ? 'Calendrier scolaire' : 'Choisir ma zone de vacances' }}
        </button>
      </div>
      <LatteDialog
        v-model:visible="calendarSettings"
        title="Calendrier scolaire"
      >
        <label>Vacances scolaires
          <select v-model="zone">
            <option value="">Ne pas afficher</option>
            <option
              v-for="name in zones"
              :key="name"
              :value="name"
            >{{ name }}</option>
          </select>
        </label>
        <label>Jours fériés
          <select v-model="selection">
            <option value="auto">Automatique · {{ publicHolidayTerritories[automaticTerritory] }}</option>
            <option
              v-for="(name, key) in publicHolidayTerritories"
              :key="key"
              :value="key"
            >{{ name }}</option>
            <option value="off">Ne pas afficher</option>
          </select>
        </label>
        <p
          v-if="schoolStatus === 'error' || publicStatus === 'error'"
          role="status"
          class="hint"
        >
          {{ schoolStatus === 'error' ? 'Le calendrier des vacances scolaires est indisponible.' : '' }}
          {{ publicStatus === 'error' ? 'Le calendrier des jours fériés est indisponible.' : '' }}
        </p>
      </LatteDialog>
      <details
        v-if="history.length"
        class="class-history"
      >
        <summary>Séances précédentes de {{ group }}</summary>
        <button
          v-for="lesson in history"
          :key="lesson.id"
          class="note-link"
          @click="emit('edit', lesson)"
        >
          <small>{{ formatDate(lesson.data.start!, { day: 'numeric', month: 'long' }) }}</small>{{
            lesson.data.title
          }}
        </button>
      </details>
    </div>
    <aside class="agenda-aside">
      <MonthPicker
        :holiday-for="forDay"
        :day="day"
        :items="agendaItems"
        @select="emit('select', $event)"
      />
      <section class="memo-card">
        <div class="memo-head">
          <StickyNote :size="19" />
          <h3>Pense-bête</h3>
          <button
            class="icon-button small"
            aria-label="Ajouter une tâche"
            @click="emit('add', 'task')"
          >
            <Plus :size="17" />
          </button>
        </div>
        <div
          v-if="tasks.length"
          class="quick-tasks"
        >
          <div
            v-for="task in tasks"
            :key="task.id"
          >
            <button
              class="check-toggle"
              :aria-label="'Terminer ' + task.data.title"
              @click="emit('toggle', task)"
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
        <button
          class="text-button"
          @click="emit('notes')"
        >
          Ouvrir le pense-bête<Next :size="15" />
        </button>
      </section>
    </aside>
  </div>
</template>

<style scoped lang="scss">
.agenda-layout {
  display: grid;
  grid-template-columns: minmax(0, 1fr) clamp(218px, 22vw, 290px);
  gap: clamp(16px, 2vw, 30px);
  align-items: start;
}

.agenda-main,
.agenda-aside {
  min-width: 0;
}

.agenda-aside {
  display: grid;
  gap: 20px;
}

.memo-card {
  background: var(--accent-tint);
  border-color: var(--latte);
  padding: 17px;
  color: var(--roast);

  p {
    margin: 13px 0 8px;
    color: var(--muted);
    font-size: 0.9rem;
  }
}

.memo-head h3 {
  font: 400 var(--card-title) var(--serif);
}

.memo-card .text-button {
  margin-top: 7px;
  color: var(--roast);
  font-size: 0.85rem;
}

.quick-tasks {
  padding: 8px 0;

  > div {
    padding: 5px 0;
  }
}

.note-excerpt {
  display: block;
}

@media (width <= 1180px) {
  .memo-card {
    padding: 13px;
  }
}

@media (width >= 951px) and (width <= 1490px) {
  .agenda-layout.weekly {
    grid-template-columns: minmax(0, 1fr);

    .agenda-aside {
      grid-template-columns: repeat(2, minmax(0, 1fr));
      align-items: start;
    }
  }
}

.sheet-actions {
  display: flex;
  flex-shrink: 0;
  gap: 2px;
  margin-inline-start: auto;
}

.calendar-options {
  display: flex;
  flex-wrap: wrap;
  gap: .25rem 1rem;
  align-items: center;
  margin-top: .45rem;

  .text-button, .weekend-option {
    padding-block: .45rem;
    color: var(--muted);
    font-size: .85rem;
  }

  .text-button { margin-inline-start: auto; }
  .weekend-option { cursor: pointer; }
}

.day-holiday {
  display: flex;
  align-items: center;
  gap: .5rem;
  padding: .65rem 1.25rem;
  background: var(--accent-tint);
  color: var(--roast);
  font-size: .875rem;
}

.day-holiday.vacation {
  background: var(--vacation-surface);
  color: var(--vacation-mark);
}

.visibility-toggle[aria-pressed='true'] {
  color: var(--espresso);
  background: var(--foam);
}

@media (width <= 1180px) {
  .agenda-layout {
    grid-template-columns: minmax(0, 1fr) 218px;
    gap: 17px;
  }

  .agenda-aside {
    gap: 15px;
  }
}

@media (width <= 960px) {
  .agenda-layout {
    grid-template-columns: minmax(0, 1fr);
  }

  .agenda-aside {
    grid-template-columns: minmax(190px, 240px) minmax(0, 1fr);
    align-items: start;
  }
}

@media (width <= 720px) {
  .agenda-layout {
    gap: 16px;
  }

  .agenda-aside {
    grid-template-columns: 1fr 1fr;
  }

}

@media (width <= 465px) {
  .agenda-aside {
    grid-template-columns: 1fr;
  }

  .agenda-main {
    :deep(.week-strip) {
      gap: 3px;
      margin-bottom: 13px;

      button {
        padding: 8px 1px 5px;
        border-radius: 6px;
      }

      button strong {
        font-size: 1.33rem;
      }

      button span {
        font-size: 0.69rem;
      }
    }
  }

}

.class-history {
  margin: 1rem 0;

  summary {
    cursor: pointer;
  }

  button {
    display: block;
    padding: 0.5rem 0;
  }

  small {
    margin-right: 0.7rem;
  }
}
</style>
